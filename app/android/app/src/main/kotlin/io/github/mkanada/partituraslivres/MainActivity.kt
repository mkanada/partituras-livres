package io.github.mkanada.partituraslivres

import android.Manifest
import android.annotation.TargetApi
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.documentfile.provider.DocumentFile
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/// Canal `io.github.mkanada.partituraslivres/downloads` (passo 15): copia os
/// arquivos baixados para `Download/Partituras Livres/` (ou para a pasta que o
/// usuário escolheu, em "Ajustes") e apaga essas cópias.
///
/// - Android 10+ (API 29): MediaStore, sem permissão de armazenamento.
/// - Android 9 e antes: pasta pública, com `WRITE_EXTERNAL_STORAGE` pedido em
///   tempo de execução (o manifesto limita essa permissão a API 28).
///
/// Canal `.../ajustes`: escolher uma pasta (SAF) e escolher um arquivo `.sf2`.
class MainActivity : FlutterActivity() {
    private val trabalho: ExecutorService = Executors.newSingleThreadExecutor()
    private val naUi = Handler(Looper.getMainLooper())

    /// Cópia esperando a resposta da permissão (só Android 9 e antes).
    private var pendente: Pendente? = null

    /// Seletores de pasta e de arquivo esperando o usuário (um de cada vez).
    private var pendentePasta: MethodChannel.Result? = null
    private var pendenteArquivo: MethodChannel.Result? = null

    private class Pendente(
        val caminho: String,
        val nome: String,
        val mime: String,
        val pasta: String?,
        val resultado: MethodChannel.Result,
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // O motor de som (cpal/AAudio) precisa da JavaVM e do Context antes de
        // abrir o aparelho de saída; sem isto, "Sem som" em todo aparelho.
        System.loadLibrary("zywny_audio")
        nativeInit(applicationContext)
    }

    /** Entrega a JavaVM e o Context ao Rust (zywny-comum, ffi.rs). */
    private external fun nativeInit(context: Context)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
            .setMethodCallHandler { chamada, resultado ->
                when (chamada.method) {
                    "salvar" -> salvar(
                        chamada.argument<String>("caminho")!!,
                        chamada.argument<String>("nome")!!,
                        chamada.argument<String>("mime")!!,
                        chamada.argument<String>("pasta"),
                        resultado,
                    )
                    "apagar" -> apagar(chamada.argument<String>("destino")!!, resultado)
                    else -> resultado.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_AJUSTES)
            .setMethodCallHandler { chamada, resultado ->
                when (chamada.method) {
                    "escolherPasta" -> escolherPasta(resultado)
                    "escolherArquivo" -> escolherArquivo(resultado)
                    else -> resultado.notImplemented()
                }
            }
    }

    private fun salvar(
        caminho: String,
        nome: String,
        mime: String,
        pasta: String?,
        resultado: MethodChannel.Result,
    ) {
        // Pasta escolhida em Ajustes: vale em qualquer versão do Android.
        if (pasta != null) {
            executar(resultado) { salvarNaPastaEscolhida(caminho, nome, mime, pasta) }
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            executar(resultado) { salvarNoMediaStore(caminho, nome, mime) }
            return
        }
        if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            executar(resultado) { salvarNaPastaPublica(caminho, nome, mime) }
            return
        }
        if (pendente != null) {
            resultado.error("ocupado", "Já há uma permissão sendo pedida. Tente de novo.", null)
            return
        }
        pendente = Pendente(caminho, nome, mime, null, resultado)
        requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), CODIGO_PERMISSAO)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CODIGO_PERMISSAO) return
        val p = pendente ?: return
        pendente = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            executar(p.resultado) { salvarNaPastaPublica(p.caminho, p.nome, p.mime) }
        } else {
            p.resultado.error(
                "sem-permissao",
                "Sem permissão para gravar em Download. Conceda o acesso ao armazenamento e tente de novo.",
                null,
            )
        }
    }

    private fun apagar(destino: String, resultado: MethodChannel.Result) {
        executar(resultado) {
            if (destino.startsWith("content://")) {
                val uri = Uri.parse(destino)
                // Arquivo de uma pasta escolhida (SAF) não sai pelo MediaStore.
                if (DocumentsContract.isDocumentUri(this, uri)) {
                    DocumentsContract.deleteDocument(contentResolver, uri)
                } else {
                    contentResolver.delete(uri, null, null)
                }
            } else {
                File(destino).delete()
            }
            ""
        }
    }

    /// Mostra o seletor de pasta do sistema. Devolve `{uri, nome}`, ou `null`
    /// se o usuário cancelar. A permissão de gravação fica guardada.
    private fun escolherPasta(resultado: MethodChannel.Result) {
        if (pendentePasta != null) {
            resultado.error("ocupado", "Já há uma escolha em andamento.", null)
            return
        }
        pendentePasta = resultado
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
        )
        startActivityForResult(intent, CODIGO_PASTA)
    }

    /// Mostra o seletor de arquivo do sistema. Copia o escolhido para o cache
    /// e devolve o caminho da cópia (o Dart lê os bytes dali).
    private fun escolherArquivo(resultado: MethodChannel.Result) {
        if (pendenteArquivo != null) {
            resultado.error("ocupado", "Já há uma escolha em andamento.", null)
            return
        }
        pendenteArquivo = resultado
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        startActivityForResult(intent, CODIGO_ARQUIVO)
    }

    // Resposta dos seletores de pasta e de arquivo (o FlutterActivity não tem
    // ActivityResultLauncher).
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val uri = data?.data
        when (requestCode) {
            CODIGO_PASTA -> {
                val r = pendentePasta ?: return
                pendentePasta = null
                if (resultCode != RESULT_OK || uri == null) {
                    r.success(null)
                    return
                }
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                )
                r.success(
                    mapOf(
                        "uri" to uri.toString(),
                        "nome" to DocumentFile.fromTreeUri(this, uri)?.name,
                    ),
                )
            }
            CODIGO_ARQUIVO -> {
                val r = pendenteArquivo ?: return
                pendenteArquivo = null
                if (resultCode != RESULT_OK || uri == null) {
                    r.success(null)
                    return
                }
                // Cópia fora da thread principal: um .sf2 tem dezenas de MB.
                trabalho.execute {
                    try {
                        val copia = File(cacheDir, "soundfont-escolhida.sf2")
                        contentResolver.openInputStream(uri)!!.use { entrada ->
                            copia.outputStream().use { entrada.copyTo(it) }
                        }
                        naUi.post { r.success(copia.path) }
                    } catch (e: Exception) {
                        naUi.post { r.error("falha", e.message ?: e.javaClass.simpleName, null) }
                    }
                }
            }
        }
    }

    /// Roda [tarefa] fora da thread principal e devolve o texto (ou o erro) ao
    /// Dart na thread principal.
    private fun executar(resultado: MethodChannel.Result, tarefa: () -> String) {
        trabalho.execute {
            try {
                val valor = tarefa()
                naUi.post { resultado.success(valor) }
            } catch (e: Exception) {
                val msg = "Não foi possível gravar em Download: ${e.message ?: e.javaClass.simpleName}"
                naUi.post { resultado.error("falha", msg, null) }
            }
        }
    }

    /// Grava na pasta escolhida em Ajustes (árvore SAF). Devolve o `content://`
    /// do arquivo criado.
    private fun salvarNaPastaEscolhida(caminho: String, nome: String, mime: String, pasta: String): String {
        val arvore = DocumentFile.fromTreeUri(this, Uri.parse(pasta))
            ?: throw IOException("a pasta escolhida não está mais disponível; escolha de novo em Ajustes")
        if (!arvore.canWrite()) {
            throw IOException("sem permissão para gravar na pasta escolhida; escolha de novo em Ajustes")
        }
        // Mesmo nome de uma cópia anterior: troca a antiga.
        arvore.findFile(nome)?.delete()
        val arquivo = arvore.createFile(mime, nome)
            ?: throw IOException("não consegui criar $nome na pasta escolhida")
        try {
            contentResolver.openOutputStream(arquivo.uri, "w")!!.use { saida ->
                File(caminho).inputStream().use { it.copyTo(saida) }
            }
        } catch (e: Exception) {
            arquivo.delete()
            throw e
        }
        return arquivo.uri.toString()
    }

    @TargetApi(Build.VERSION_CODES.Q)
    private fun salvarNoMediaStore(caminho: String, nome: String, mime: String): String {
        val resolver = contentResolver
        val colecao = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)

        // Mesmo nome de uma cópia anterior (ex.: depois de reinstalar): troca a
        // antiga, para não aparecer "(1)" na pasta.
        resolver.query(
            colecao,
            arrayOf(MediaStore.Downloads._ID),
            "${MediaStore.Downloads.DISPLAY_NAME} = ? AND ${MediaStore.Downloads.RELATIVE_PATH} = ?",
            arrayOf(nome, PASTA_RELATIVA),
            null,
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                try {
                    resolver.delete(ContentUris.withAppendedId(colecao, cursor.getLong(0)), null, null)
                } catch (_: Exception) {
                    // Sem permissão para apagar: o MediaStore renomeia a nova.
                }
            }
        }

        val valores = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, nome)
            put(MediaStore.Downloads.MIME_TYPE, mime)
            put(MediaStore.Downloads.RELATIVE_PATH, PASTA_RELATIVA)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(colecao, valores)
            ?: throw IOException("o MediaStore não criou o arquivo")
        try {
            resolver.openOutputStream(uri, "w")!!.use { saida ->
                File(caminho).inputStream().use { it.copyTo(saida) }
            }
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        valores.clear()
        valores.put(MediaStore.Downloads.IS_PENDING, 0)
        resolver.update(uri, valores, null, null)
        return uri.toString()
    }

    @Suppress("DEPRECATION")
    private fun salvarNaPastaPublica(caminho: String, nome: String, mime: String): String {
        val pasta = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            PASTA,
        )
        if (!pasta.isDirectory && !pasta.mkdirs()) {
            throw IOException("não consegui criar a pasta ${pasta.path}")
        }
        val destino = File(pasta, nome)
        File(caminho).copyTo(destino, overwrite = true)
        // Sem isto, o arquivo só aparece no Arquivos depois de reiniciar.
        MediaScannerConnection.scanFile(this, arrayOf(destino.path), arrayOf(mime), null)
        return destino.path
    }

    override fun onDestroy() {
        trabalho.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val CANAL = "io.github.mkanada.partituraslivres/downloads"
        private const val CANAL_AJUSTES = "io.github.mkanada.partituraslivres/ajustes"
        private const val PASTA = "Partituras Livres"
        private const val PASTA_RELATIVA = "Download/Partituras Livres/"
        private const val CODIGO_PERMISSAO = 15
        private const val CODIGO_PASTA = 16
        private const val CODIGO_ARQUIVO = 17
    }
}
