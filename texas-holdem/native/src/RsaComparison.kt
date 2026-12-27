package symbols

import java.net.Socket
import java.security.KeyStore
import java.security.Principal
import java.security.PrivateKey
import java.security.cert.X509Certificate
import java.security.interfaces.RSAPublicKey
import javax.net.ssl.SSLEngine
import javax.net.ssl.X509ExtendedKeyManager

const val RSA_ALIAS = "symbol-rsa-comparison-v5"

fun probeRsa(store: KeyStore, progress: (String) -> Unit, generate: () -> Unit): ProbeResult {
    progress("Check RSA alias")
    if (!store.containsAlias(RSA_ALIAS)) {
        progress("Generate key")
        generate()
    }
    progress("Read RSA certificate")
    val cert = store.getCertificate(RSA_ALIAS) as? X509Certificate ?: throw ProbeFailure("No certificate")
    val publicKey = cert.publicKey as? RSAPublicKey ?: throw ProbeFailure("Not RSA")
    if (publicKey.modulus.bitLength() != 2048) throw ProbeFailure("Wrong key size")
    progress("RSA key lookup")
    val key = store.getKey(RSA_ALIAS, null) as? PrivateKey ?: throw ProbeFailure("No private key")
    return exerciseKey(key, publicKey, "SHA256withRSA", arrayOf(RsaIdentity(key, cert)), progress)
}

private class RsaIdentity(private val key: PrivateKey, private val cert: X509Certificate) :
    X509ExtendedKeyManager() {
    override fun getPrivateKey(alias: String?) = key.takeIf { alias == RSA_ALIAS }
    override fun getCertificateChain(alias: String?) = arrayOf(cert).takeIf { alias == RSA_ALIAS }
    override fun getServerAliases(type: String?, issuers: Array<out Principal>?) =
        arrayOf(RSA_ALIAS).takeIf { type == "RSA" }
    override fun chooseServerAlias(type: String?, issuers: Array<out Principal>?, socket: Socket?) =
        RSA_ALIAS.takeIf { type == "RSA" }
    override fun chooseEngineServerAlias(type: String?, issuers: Array<out Principal>?, engine: SSLEngine?) =
        RSA_ALIAS.takeIf { type == "RSA" }
    override fun getClientAliases(type: String?, issuers: Array<out Principal>?): Array<String>? = null
    override fun chooseClientAlias(types: Array<out String>?, issuers: Array<out Principal>?, socket: Socket?): String? = null
}
