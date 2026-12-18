package io.github.mkanada.partituraslivres

import android.Manifest
import android.annotation.TargetApi
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/// Canal `io.github.mkanada.partituraslivres/downloads` (passo 15): copia os
/// arquivos baixados para `Download/Partituras PDMX/` e apaga essas cópias.
///
/// - Android 10+ (API 29): MediaStore, sem permissão de armazenamento.
/// - Android 9 e antes: pasta pública, com `WRITE_EXTERNAL_STORAGE` pedido em
///   tempo de execução (o manifesto limita essa permissão a API 28).
class MainActivity : FlutterActivity() {
    private val trabalho: ExecutorService = Executors.newSingleThreadExecutor()
    private val naUi = Handler(Looper.getMainLooper())

    /// Cópia esperando a resposta da permissão (só Android 9 e antes).
    private var pendente: Pendente? = null

    private class Pendente(
        val caminho: String,
        val nome: String,
        val mime: String,
        val resultado: MethodChannel.Result,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
            .setMethodCallHandler { chamada, resultado ->
                when (chamada.method) {
                    "salvar" -> salvar(
                        chamada.argument<String>("caminho")!!,
                        chamada.argument<String>("nome")!!,
                        chamada.argument<String>("mime")!!,
                        resultado,
                    )
                    "apagar" -> apagar(chamada.argument<String>("destino")!!, resultado)
                    else -> resultado.notImplemented()
                }
            }
    }

    private fun salvar(caminho: String, nome: String, mime: String, resultado: MethodChannel.Result) {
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
        pendente = Pendente(caminho, nome, mime, resultado)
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
                contentResolver.delete(Uri.parse(destino), null, null)
            } else {
                File(destino).delete()
            }
            ""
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
        private const val PASTA = "Partituras PDMX"
        private const val PASTA_RELATIVA = "Download/Partituras PDMX/"
        private const val CODIGO_PERMISSAO = 15
    }
}
