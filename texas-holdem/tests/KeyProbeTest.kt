package symbols

import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.tls.HandshakeCertificates
import okhttp3.tls.HeldCertificate
import java.net.InetAddress
import java.net.Proxy
import java.net.URL
import java.security.cert.X509Certificate
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLHandshakeException
import org.junit.Assert.*
import org.junit.Test
import java.security.KeyStore

class KeyProbeTest {
    private val store = KeyStore.getInstance("PKCS12").apply { load(null) }

    private fun generate() {
        val fixture = HeldCertificate.Builder().ecdsa256().addSubjectAlternativeName("127.0.0.1").build()
        store.setKeyEntry(PROBE_ALIAS, fixture.keyPair.private, null, arrayOf(fixture.certificate))
    }

    @Test fun providerFailureIdentifiesStageWithoutMessages() {
        var stage = "start"
        val error = assertThrows(java.security.ProviderException::class.java) {
            probeKey(store, true, null, { stage = it }) {
                throw java.security.ProviderException("private detail", IllegalStateException("sensitive"))
            }
        }
        assertEquals("Generate key: ProviderException / Android 17", probeDiagnostic(stage, error, 17))
        assertEquals("Generate key: ProviderException / Android n/a", probeDiagnostic(stage, error, null))
        assertFalse(store.containsAlias(PROBE_ALIAS))
    }

    @Test fun unrecordedKeyIsNeverReplaced() {
        generate()
        val original = store.getCertificate(PROBE_ALIAS)
        val error = assertThrows(ProbeFailure::class.java) {
            probeKey(store, true, null) { fail("Replaced an unrecorded key") }
        }
        assertEquals("Original fingerprint missing", error.reason)
        assertEquals(original, store.getCertificate(PROBE_ALIAS))
    }

    @Test fun rsaComparisonServesOnlyItsOwnIdentity() {
        generate()
        val previous = store.getCertificate(PROBE_ALIAS)
        val probe = probeRsa(store, {}) {
            val fixture = HeldCertificate.Builder().rsa2048().addSubjectAlternativeName("127.0.0.1").build()
            store.setKeyEntry(RSA_ALIAS, fixture.keyPair.private, null, arrayOf(fixture.certificate))
        }
        assertEquals(previous, store.getCertificate(PROBE_ALIAS))
        val reopened = probeRsa(store, {}) { fail("Replaced existing RSA key") }
        assertEquals(probe.fingerprint, reopened.fingerprint)
        checkHttps(probe, store.getCertificate(RSA_ALIAS) as X509Certificate)
    }

    @Test fun rsaFailureDoesNotFallBackToEc() {
        generate()
        var stage = ""
        val error = assertThrows(java.security.ProviderException::class.java) {
            probeRsa(store, { stage = it }) { throw java.security.ProviderException("private detail") }
        }
        assertEquals("Generate key: ProviderException / Android 10", probeDiagnostic(stage, error, 10))
        assertFalse(store.containsAlias(RSA_ALIAS))
    }

    @Test fun localHttpsRequiresTrustedTestIdentity() {
        val probe = probeKey(store, true, null, generate = ::generate)
        checkHttps(probe, store.getCertificate(PROBE_ALIAS) as X509Certificate)
    }

    private fun checkHttps(probe: ProbeResult, certificate: X509Certificate) {
        val client = HandshakeCertificates.Builder().addTrustedCertificate(certificate).build()
        val server = MockWebServer()
        server.useHttps(probe.context.socketFactory, false)
        val table = Table()
        repeat(2) { server.enqueue(MockResponse().setBody(table.join(null)!!.symbol)) }
        server.start(InetAddress.getByName("127.0.0.1"), 0)
        try {
            val url = URL("https://127.0.0.1:${server.port}/symbol")
            fun connect() = (url.openConnection(Proxy.NO_PROXY) as HttpsURLConnection).apply {
                readTimeout = 3000
                connectTimeout = 3000
            }
            assertThrows(SSLHandshakeException::class.java) { connect().connect() }
            val symbols = List(2) {
                val connection = connect()
                connection.sslSocketFactory = client.sslSocketFactory()
                connection.inputStream.bufferedReader().use { it.readText() }
            }
            assertTrue(symbols.all { it.length == 1 })
            assertNotEquals(symbols[0], symbols[1])
        } finally {
            server.shutdown()
        }
    }

    @Test fun reuseAndFailClosedAfterUpdate() {
        val first = probeKey(store, true, null, generate = ::generate)
        assertTrue(first.fingerprint.matches(Regex("[0-9A-F]{64}")))
        val reopened = probeKey(store, true, first.fingerprint) { fail("Replaced key on restart") }
        assertEquals(first.fingerprint, reopened.fingerprint)
        assertThrows(ProbeFailure::class.java) {
            probeKey(store, false, null) { fail("Missing original fingerprint") }
        }
        val next = probeKey(store, false, first.fingerprint) { fail("Unexpected generation") }
        assertEquals(first.fingerprint, next.fingerprint)

        store.deleteEntry(PROBE_ALIAS)
        assertThrows(ProbeFailure::class.java) {
            probeKey(store, false, first.fingerprint) { fail("Replaced missing key") }
        }
        assertThrows(ProbeFailure::class.java) {
            probeKey(store, false, null) { fail("Provisioned on verification") }
        }
        generate()
        assertThrows(ProbeFailure::class.java) {
            probeKey(store, false, first.fingerprint) { fail("Replaced changed key") }
        }
    }
}
