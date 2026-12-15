package com.mirdaily.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.WindowManager
import java.nio.ByteBuffer
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Vibración por Vibrator/VibratorManager directamente (no por
 * View.performHapticFeedback, que en muchos móviles Android con skins OEM
 * (Oppo/OnePlus/Realme entre otros) queda silenciado por el interruptor de
 * "vibración táctil" del sistema aunque la vibración general esté activada,
 * haciendo que HapticFeedback.lightImpact()/mediumImpact()/heavyImpact() de
 * Flutter no se note. Esta vía solo depende del interruptor general de
 * vibración (y del permiso VIBRATE, ya declarado en el manifest).
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.mirdaily.app/haptics"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Foto de un trozo de la ventana tal como se ve, vistas nativas incluidas. La usa la
        // Academia de Electros al salir: su WebView va con composición híbrida, que Flutter no
        // puede fotografiar ni fundir; con la foto encima, la transición de salida funde la foto.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mirdaily.app/captura")
            .setMethodCallHandler { call, result ->
                if (call.method != "ventana" || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val x = call.argument<Int>("x") ?: 0
                val y = call.argument<Int>("y") ?: 0
                val w = call.argument<Int>("w") ?: 0
                val h = call.argument<Int>("h") ?: 0
                if (w <= 0 || h <= 0) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                PixelCopy.request(window, Rect(x, y, x + w, y + h), bitmap, { estado ->
                    if (estado == PixelCopy.SUCCESS) {
                        val buffer = ByteBuffer.allocate(bitmap.byteCount)
                        bitmap.copyPixelsToBuffer(buffer)
                        bitmap.recycle()
                        result.success(mapOf("w" to w, "h" to h, "px" to buffer.array()))
                    } else {
                        bitmap.recycle()
                        result.success(null)
                    }
                }, Handler(Looper.getMainLooper()))
            }
        // Pantalla siempre encendida, para el modo examen (4 h 30 leyendo). Es un permiso de la ventana: al
        // salir de la app deja de valer solo.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mirdaily.app/pantalla")
            .setMethodCallHandler { call, result ->
                if (call.method != "encendida") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (call.arguments == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "vibrate" -> {
                        val ms = (call.argument<Int>("ms") ?: 20).toLong()
                        val amplitude = call.argument<Int>("amplitude") ?: 180
                        vibrate(ms, amplitude)
                        result.success(null)
                    }
                    "vibratePattern" -> {
                        val timings = (call.argument<List<Int>>("timings") ?: emptyList())
                            .map { it.toLong() }
                            .toLongArray()
                        val amplitudes = call.argument<List<Int>>("amplitudes")?.toIntArray()
                        vibratePattern(timings, amplitudes)
                        result.success(null)
                    }
                    "cancel" -> {
                        getVibrator()?.cancel()
                        result.success(null)
                    }
                    /**
                     * Qué sabe hacer el motor de este aparato.
                     *
                     * `hasAmplitudeControl` es LA pregunta: si es false,
                     * `createOneShot(ms, amplitud)` IGNORA la amplitud y
                     * vibra a full siempre. Una rampa de intensidad montada
                     * encima de eso no escala nada, por muy bien que estén
                     * calculados los números que se mandan desde Dart.
                     */
                    "capabilities" -> {
                        val v = getVibrator()
                        val amplitud =
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                v?.hasAmplitudeControl() ?: false
                            } else {
                                false
                            }
                        result.success(
                            mapOf(
                                "hasVibrator" to (v?.hasVibrator() ?: false),
                                "hasAmplitudeControl" to amplitud,
                                "sdk" to Build.VERSION.SDK_INT,
                                "device" to "${Build.MANUFACTURER} ${Build.MODEL}"
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun vibrate(ms: Long, amplitude: Int) {
        val vibrator = getVibrator() ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(
                VibrationEffect.createOneShot(ms, amplitude.coerceIn(1, 255))
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(ms)
        }
    }

    /**
     * Patrón (golpe + zumbido sostenido, etc.) para efectos más "explosivos"
     * y largos que un solo impacto — p. ej. la explosión de confeti.
     * [timings]: duración de cada tramo en ms (delay/on/off/on/...).
     * [amplitudes]: amplitud (0-255) de cada tramo; 0 = silencio. Si es null,
     * se asume ON a máxima amplitud en los tramos impares (patrón clásico
     * delay-on-off-on-...).
     */
    private fun vibratePattern(timings: LongArray, amplitudes: IntArray?) {
        if (timings.isEmpty()) return
        val vibrator = getVibrator() ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val amps = amplitudes ?: IntArray(timings.size) { i -> if (i % 2 == 1) 255 else 0 }
            vibrator.vibrate(VibrationEffect.createWaveform(timings, amps, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
        }
    }
}
