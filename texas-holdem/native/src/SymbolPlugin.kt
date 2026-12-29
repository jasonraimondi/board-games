package `fun`.boardtable.symbols

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.util.Log
import kotlin.concurrent.thread
import symbols.probeDiagnostic
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import com.godot.game.BuildConfig
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import symbols.PROBE_ALIAS
import symbols.ProbeFailure
import symbols.SymbolServer
import family.FamilyServer
import family.chipMix
import symbols.probeKey
import symbols.probeRsa
import symbols.RSA_ALIAS
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.spec.ECGenParameterSpec
import java.net.Inet4Address
import java.net.NetworkInterface

class SymbolPlugin(godot: Godot) : GodotPlugin(godot) {
    private var server: SymbolServer? = null
    private var family: FamilyServer? = null
    @Volatile private var menuOpen = false
    private val overlay = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            menuOpen = intent.getBooleanExtra("visible", false)
        }
    }

    override fun getPluginName() = "SymbolTable"

    @Volatile private var report = ""

    @UsedByGodot
    fun keyStatus() = report

    @UsedByGodot
    @Synchronized
    fun startKeyCheck() {
        if (report.isNotEmpty()) return
        report = "Starting key check"
        thread(name = "KeyCheck", isDaemon = true) {
            report = keyCheck()
            Log.i("BoardKeyCheck", report.substringBefore('\n'))
        }
    }

    private fun keyCheck(): String {
        val mode = when (BuildConfig.VERSION_CODE) {
            4 -> "Setup"
            5 -> "RSA-2048"
            6 -> "Verify"
            else -> return "FAIL: Unknown build"
        }
        var stage = "Open keystore"
        fun progress(name: String) {
            stage = name
            report = "$mode: $stage"
            Log.i("BoardKeyCheck", report)
        }
        return try {
            progress(stage)
            val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            if (BuildConfig.VERSION_CODE == 5) {
                val result = probeRsa(store, ::progress) {
                    progress("RSA parameters")
                    val spec = KeyGenParameterSpec.Builder(RSA_ALIAS,
                        KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY)
                        .setKeySize(2048)
                        .setDigests(KeyProperties.DIGEST_SHA256)
                        .setSignaturePaddings(KeyProperties.SIGNATURE_PADDING_RSA_PKCS1,
                            KeyProperties.SIGNATURE_PADDING_RSA_PSS)
                        .build()
                    progress("Init generator")
                    KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_RSA, "AndroidKeyStore").run {
                        initialize(spec)
                        progress("Generate key")
                        generateKeyPair()
                    }
                }
                progress("Check key format")
                if (store.getKey(RSA_ALIAS, null).format != null) throw ProbeFailure("Exportable key")
                return "$mode PASS\n" + result.fingerprint.chunked(32).joinToString("\n")
            }
            progress("Read fingerprint")
            val prefs = requireNotNull(activity).getSharedPreferences(PROBE_ALIAS, Context.MODE_PRIVATE)
            val saved = prefs.getString("fingerprint", null)
            val result = probeKey(store, BuildConfig.VERSION_CODE == 4, saved, ::progress) {
                progress("Key parameters")
                val spec = KeyGenParameterSpec.Builder(PROBE_ALIAS,
                    KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY)
                    .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                    .setDigests(KeyProperties.DIGEST_SHA256)
                    .build()
                KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").run {
                    progress("Init generator")
                    initialize(spec)
                    progress("Generate key")
                    generateKeyPair()
                }
            }
            progress("Check key format")
            if (store.getKey(PROBE_ALIAS, null).format != null) throw ProbeFailure("Exportable key")
            progress("Save fingerprint")
            if (saved == null && !prefs.edit().putString("fingerprint", result.fingerprint).commit()) {
                throw ProbeFailure("Fingerprint not saved")
            }
            val outcome = if (saved == null) "Key created" else "Same key"
            "$mode PASS: $outcome\n" + result.fingerprint.chunked(32).joinToString("\n")
        } catch (e: Exception) {
            val code = if (Build.VERSION.SDK_INT >= 33) {
                generateSequence<Throwable>(e) { it.cause }.take(8)
                    .filterIsInstance<android.security.KeyStoreException>().firstOrNull()?.numericErrorCode
            } else null
            "$mode FAIL: " + probeDiagnostic(stage, e, code)
        }
    }

    @UsedByGodot
    fun openTable(page: String): ByteArray {
        if (BuildConfig.VERSION_CODE != 1 || page.isBlank()) return byteArrayOf()
        return try {
            val instance = SymbolServer(privateAddress(), page)
            server = instance
            instance.start()
            val qr = instance.qr()
            ByteArray(qr.width * qr.height) { if (qr[it % qr.width, it / qr.width]) 0 else -1 }
        } catch (_: Exception) {
            server?.stop()
            server = null
            byteArrayOf()
        }
    }

    @UsedByGodot
    fun seatNumbers() = server?.numbers() ?: intArrayOf()

    private fun privateAddress() = NetworkInterface.getNetworkInterfaces().toList()
        .flatMap { it.inetAddresses.toList() }
        .filterIsInstance<Inet4Address>().single { it.isSiteLocalAddress }.hostAddress!!

    @UsedByGodot
    fun openFamily(page: String): Boolean {
        if (BuildConfig.VERSION_CODE < 9 || page.isBlank()) return false
        return try {
            family = FamilyServer(privateAddress(), page)
            family!!.start()
            // Board's menu lies over a running game, so Android may send no pause. The SDK gets this broadcast but does not pass it on.
            activity!!.applicationContext.registerReceiver(overlay, IntentFilter("co.harrishill.action.OVERLAY_VISIBILITY_CHANGED"))
            true
        } catch (_: Exception) {
            family?.stop()
            family = null
            false
        }
    }

    @UsedByGodot
    fun menuOpen() = menuOpen

    @UsedByGodot
    fun familyMix(total: Int) = chipMix(total.toLong()).map { it.toInt() }.toIntArray()

    @UsedByGodot
    fun familyQr() = family!!.qr()

    @UsedByGodot
    fun familyBoard() = family!!.board()

    @UsedByGodot
    fun familyAction(action: String, revision: Int) = family!!.act(action, revision)

    override fun onGodotTerminating() {
        family?.stop()
        family = null
        server?.stop()
        server = null
    }
}
