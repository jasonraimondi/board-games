package symbols

import java.security.KeyStore
import java.security.PrivateKey
import java.security.PublicKey
import javax.net.ssl.KeyManager
import java.security.MessageDigest
import java.security.SecureRandom
import java.security.Signature
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.X509KeyManager

const val PROBE_ALIAS = "symbol-key-probe"
class ProbeFailure(val reason: String) : Exception()
class ProbeResult(val fingerprint: String, val context: SSLContext)

fun probeDiagnostic(stage: String, error: Exception, code: Int?): String {
    val category = if (error is ProbeFailure) error.reason else error.javaClass.simpleName
    return "$stage: ${category.take(36)} / Android ${code ?: "n/a"}"
}

fun probeKey(store: KeyStore, setup: Boolean, saved: String?,
             progress: (String) -> Unit = {}, generate: () -> Unit): ProbeResult {
    progress("Check alias")
    if (!store.containsAlias(PROBE_ALIAS)) {
        if (!setup || saved != null) throw ProbeFailure("Key missing")
        progress("Generate key")
        generate()
    } else if (saved == null) {
        throw ProbeFailure("Original fingerprint missing")
    }

    progress("Read certificate")
    val publicKey = store.getCertificate(PROBE_ALIAS).publicKey
    val fingerprint = fingerprint(publicKey)
    if (saved != null && saved != fingerprint) throw ProbeFailure("Key changed")

    progress("TLS manager")
    val managers = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm())
    managers.init(store, null)
    val manager = managers.keyManagers.filterIsInstance<X509KeyManager>().single()
    progress("TLS key lookup")
    val key = manager.getPrivateKey(PROBE_ALIAS) ?: throw ProbeFailure("TLS key unavailable")
    return exerciseKey(key, publicKey, "SHA256withECDSA", managers.keyManagers, progress)
}

private fun fingerprint(key: PublicKey) = MessageDigest.getInstance("SHA-256").digest(key.encoded)
    .joinToString("") { "%02X".format(it) }

internal fun exerciseKey(key: PrivateKey, publicKey: PublicKey, algorithm: String,
                         managers: Array<KeyManager>, progress: (String) -> Unit): ProbeResult {
    progress("Sign challenge")
    val challenge = ByteArray(32).also(SecureRandom()::nextBytes)
    val signature = Signature.getInstance(algorithm).run {
        initSign(key)
        update(challenge)
        sign()
    }
    progress("Verify signature")
    val valid = Signature.getInstance(algorithm).run {
        initVerify(publicKey)
        update(challenge)
        verify(signature)
    }
    if (!valid) throw ProbeFailure("Signature check failed")

    progress("TLS context")
    val context = SSLContext.getInstance("TLS")
    context.init(managers, null, null)
    progress("TLS engine")
    context.createSSLEngine().apply {
        useClientMode = false
        beginHandshake()
        closeOutbound()
    }
    return ProbeResult(fingerprint(publicKey), context)
}
