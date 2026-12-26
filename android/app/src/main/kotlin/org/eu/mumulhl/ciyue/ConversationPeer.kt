package org.eu.mumulhl.ciyue

import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.DataInputStream
import java.io.DataOutputStream
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.concurrent.thread

@SuppressLint("MissingPermission")
internal class ConversationPeer(private val activity: Activity, private val channel: MethodChannel) {
    private val service = UUID.fromString("6662001a-4126-4777-a7fe-769d24f98f0c")
    private val adapter get() = activity.getSystemService(BluetoothManager::class.java)?.adapter
    @Volatile private var epoch = 0
    private var server: BluetoothServerSocket? = null
    private var writer: ExecutorService? = null
    private var socket: BluetoothSocket? = null

    @Synchronized fun close() {
        epoch++
        writer?.shutdown()
        writer = null
        runCatching { server?.close() }
        runCatching { socket?.close() }
        server = null
        socket = null
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "peerClose" -> close()
                "peerDevices" -> return result.success(adapter?.bondedDevices?.associate {
                    it.address to (it.name ?: it.address)
                }.orEmpty())
                "peerHost", "peerJoin" -> {
                    val address = call.arguments as String
                    val device = requireNotNull(adapter?.bondedDevices?.firstOrNull { it.address == address })
                    close()
                    val id = epoch
                    thread {
                        try {
                            val connection = if (call.method == "peerHost") {
                                val listener = requireNotNull(adapter).listenUsingRfcommWithServiceRecord("Ciyue", service)
                                synchronized(this) {
                                    if (id != epoch) { listener.close(); return@thread }
                                    server = listener
                                }
                                listener.use { it.accept(60000) }
                            } else {
                                val client = device.createRfcommSocketToServiceRecord(service)
                                synchronized(this) {
                                    if (id != epoch) { client.close(); return@thread }
                                    socket = client
                                }
                                client.connect()
                                client
                            }
                            connection.use { peer ->
                                require(peer.remoteDevice == device)
                                synchronized(this) {
                                    if (id != epoch) return@thread
                                    socket = peer
                                    writer = Executors.newSingleThreadExecutor()
                                }
                                notifyPeer(id, "connected")
                                val input = DataInputStream(peer.inputStream)
                                while (id == epoch) {
                                    val data = input.readUTF()
                                    require(data.length in 4..8003 && data.take(3) in listOf("fa:", "en:"))
                                    notifyPeer(id, data)
                                }
                            }
                        } catch (_: Exception) {
                            notifyPeer(id, "closed")
                        }
                    }
                }
                "peerSend" -> {
                    val data = call.arguments as String
                    require(data.length in 4..8003)
                    val peer = requireNotNull(socket)
                    val id = epoch
                    requireNotNull(writer).execute {
                        val ok = runCatching {
                            check(epoch == id)
                            DataOutputStream(peer.outputStream).apply { writeUTF(data); flush() }
                        }.isSuccess
                        activity.runOnUiThread {
                            if (ok && epoch == id) result.success(null)
                            else result.error("peer", null, null)
                        }
                    }
                    return
                }
                else -> return result.notImplemented()
            }
            result.success(null)
        } catch (_: Exception) {
            result.error("peer", null, null)
        }
    }

    private fun notifyPeer(id: Int, message: String) {
        activity.runOnUiThread {
            if (id == epoch) {
                if (message == "closed") close()
                channel.invokeMethod("peer", message)
            }
        }
    }
}
