package com.sequent.sequent

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.IOException
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * Native Android Bluetooth Classic (RFCOMM) host-hub bridge for Sequent.
 *
 * Uses a single fixed RFCOMM service UUID so friends can host/join locally
 * with zero internet connection and no Google Play Services dependency.
 */
class BluetoothBridge(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    companion object {
        private val APP_UUID: UUID =
            UUID.fromString("8ce255c0-200a-11e0-ac64-0800200c9a66")
        private const val SERVICE_NAME = "SequentGame"
        const val REQ_PERMISSIONS = 4101
        const val REQ_ENABLE_BT = 4102
        const val REQ_DISCOVERABLE = 4103
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newCachedThreadPool()
    private val bluetoothAdapter: BluetoothAdapter? by lazy {
        val manager =
            activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        manager?.adapter
    }

    private var eventSink: EventChannel.EventSink? = null
    private var receiverRegistered = false

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingEnableResult: MethodChannel.Result? = null
    private var pendingDiscoverableResult: MethodChannel.Result? = null

    @Volatile
    private var hosting = false
    private var serverSocket: BluetoothServerSocket? = null
    private val clientSockets = ConcurrentHashMap<String, ClientConnection>()
    private var hostConnection: ClientConnection? = null
    private var clientCounter = 0

    private class ClientConnection(
        val id: String,
        val socket: BluetoothSocket,
        val writer: OutputStreamWriter,
    ) {
        @Synchronized
        fun writeLine(line: String) {
            val payload = if (line.endsWith("\n")) line else "$line\n"
            writer.write(payload)
            writer.flush()
        }

        fun closeQuietly() {
            try {
                socket.close()
            } catch (_: IOException) {
            }
        }
    }

    private val discoveryReceiver = object : BroadcastReceiver() {
        @SuppressLint("MissingPermission")
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                BluetoothDevice.ACTION_FOUND -> {
                    val device: BluetoothDevice? =
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            intent.getParcelableExtra(
                                BluetoothDevice.EXTRA_DEVICE,
                                BluetoothDevice::class.java,
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                        }
                    device?.let {
                        val safeName = try {
                            it.name ?: "Android Device"
                        } catch (_: SecurityException) {
                            "Android Device"
                        }
                        emit(
                            mapOf(
                                "event" to "deviceFound",
                                "name" to safeName,
                                "address" to it.address,
                                "paired" to (it.bondState == BluetoothDevice.BOND_BONDED),
                            ),
                        )
                    }
                }

                BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> {
                    emit(mapOf("event" to "discoveryFinished"))
                }
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun emit(payload: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(payload) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(bluetoothAdapter != null)
            "isEnabled" -> result.success(bluetoothAdapter?.isEnabled == true)
            "requestPermissions" -> handleRequestPermissions(result)
            "requestEnable" -> handleRequestEnable(result)
            "requestDiscoverable" -> {
                val duration = call.argument<Int>("duration") ?: 120
                handleRequestDiscoverable(duration, result)
            }
            "getPairedDevices" -> handleGetPairedDevices(result)
            "startDiscovery" -> handleStartDiscovery(result)
            "stopDiscovery" -> handleStopDiscovery(result)
            "startHost" -> handleStartHost(result)
            "stopHost" -> {
                stopHostInternal()
                result.success(null)
            }
            "connect" -> {
                val address = call.argument<String>("address") ?: ""
                handleConnect(address, result)
            }
            "disconnect" -> {
                disconnectInternal()
                result.success(null)
            }
            "sendToClient" -> {
                val clientId = call.argument<String>("clientId") ?: ""
                val line = call.argument<String>("line") ?: ""
                sendToClient(clientId, line, result)
            }
            "sendToHost" -> {
                val line = call.argument<String>("line") ?: ""
                sendToHost(line, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun requiredPermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_ADVERTISE,
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    private fun hasAllPermissions(): Boolean {
        return requiredPermissions().all { perm ->
            ContextCompat.checkSelfPermission(activity, perm) ==
                PackageManager.PERMISSION_GRANTED
        }
    }

    private fun handleRequestPermissions(result: MethodChannel.Result) {
        if (hasAllPermissions()) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(activity, requiredPermissions(), REQ_PERMISSIONS)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQ_PERMISSIONS) return false
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        return true
    }

    @SuppressLint("MissingPermission")
    private fun handleRequestEnable(result: MethodChannel.Result) {
        if (bluetoothAdapter == null) {
            result.success(false)
            return
        }
        if (bluetoothAdapter?.isEnabled == true) {
            result.success(true)
            return
        }
        pendingEnableResult = result
        try {
            val intent = Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQ_ENABLE_BT)
        } catch (_: SecurityException) {
            pendingEnableResult?.success(false)
            pendingEnableResult = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleRequestDiscoverable(duration: Int, result: MethodChannel.Result) {
        pendingDiscoverableResult = result
        try {
            val intent = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE).apply {
                putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, duration.coerceIn(30, 300))
            }
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQ_DISCOVERABLE)
        } catch (_: SecurityException) {
            pendingDiscoverableResult?.success(false)
            pendingDiscoverableResult = null
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        return when (requestCode) {
            REQ_ENABLE_BT -> {
                pendingEnableResult?.success(resultCode == Activity.RESULT_OK)
                pendingEnableResult = null
                true
            }
            REQ_DISCOVERABLE -> {
                pendingDiscoverableResult?.success(resultCode != Activity.RESULT_CANCELED)
                pendingDiscoverableResult = null
                true
            }
            else -> false
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleGetPairedDevices(result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null || !hasAllPermissions()) {
            result.success(emptyList<Map<String, Any>>())
            return
        }
        try {
            val list = adapter.bondedDevices.map { device ->
                mapOf(
                    "name" to (device.name ?: "Paired Device"),
                    "address" to device.address,
                )
            }
            result.success(list)
        } catch (e: SecurityException) {
            result.error("SECURITY", e.message, null)
        }
    }

    private fun registerDiscoveryReceiverIfNeeded() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.registerReceiver(discoveryReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            activity.registerReceiver(discoveryReceiver, filter)
        }
        receiverRegistered = true
    }

    @SuppressLint("MissingPermission")
    private fun handleStartDiscovery(result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null) {
            result.error("UNSUPPORTED", "Bluetooth is not supported.", null)
            return
        }
        registerDiscoveryReceiverIfNeeded()
        try {
            if (adapter.isDiscovering) {
                adapter.cancelDiscovery()
            }
            adapter.startDiscovery()
            result.success(null)
        } catch (e: SecurityException) {
            result.error("SECURITY", e.message, null)
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleStopDiscovery(result: MethodChannel.Result) {
        try {
            if (bluetoothAdapter?.isDiscovering == true) {
                bluetoothAdapter?.cancelDiscovery()
            }
        } catch (_: SecurityException) {
        }
        result.success(null)
    }

    @SuppressLint("MissingPermission")
    private fun handleStartHost(result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null) {
            result.error("UNSUPPORTED", "Bluetooth is not supported.", null)
            return
        }
        stopHostInternal()
        hosting = true
        ioExecutor.execute {
            try {
                val server = adapter.listenUsingRfcommWithServiceRecord(SERVICE_NAME, APP_UUID)
                serverSocket = server
                mainHandler.post { result.success(null) }

                while (hosting) {
                    val socket = try {
                        server.accept()
                    } catch (_: IOException) {
                        break
                    } ?: continue

                    val clientId = "c${++clientCounter}"
                    val conn = ClientConnection(
                        id = clientId,
                        socket = socket,
                        writer = OutputStreamWriter(socket.outputStream, Charsets.UTF_8),
                    )
                    clientSockets[clientId] = conn
                    val name = try {
                        socket.remoteDevice?.name ?: "Player"
                    } catch (_: SecurityException) {
                        "Player"
                    }
                    emit(
                        mapOf(
                            "event" to "clientConnected",
                            "clientId" to clientId,
                            "name" to name,
                        ),
                    )
                    ioExecutor.execute { readLoop(conn, isHostReader = true) }
                }
            } catch (e: Exception) {
                hosting = false
                emit(mapOf("event" to "error", "message" to (e.message ?: "Host failed")))
                mainHandler.post {
                    try {
                        result.error("HOST_FAILED", e.message, null)
                    } catch (_: IllegalStateException) {
                    }
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleConnect(address: String, result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null || address.isBlank()) {
            result.error("INVALID", "Invalid Bluetooth host address.", null)
            return
        }
        disconnectInternal()
        ioExecutor.execute {
            try {
                if (adapter.isDiscovering) {
                    adapter.cancelDiscovery()
                }
                val device = adapter.getRemoteDevice(address)
                val socket = device.createRfcommSocketToServiceRecord(APP_UUID)
                socket.connect()
                val conn = ClientConnection(
                    id = "host",
                    socket = socket,
                    writer = OutputStreamWriter(socket.outputStream, Charsets.UTF_8),
                )
                hostConnection = conn
                val hostName = try {
                    device.name ?: "Host"
                } catch (_: SecurityException) {
                    "Host"
                }
                emit(mapOf("event" to "connectedToHost", "name" to hostName))
                mainHandler.post { result.success(null) }
                readLoop(conn, isHostReader = false)
            } catch (e: Exception) {
                emit(
                    mapOf(
                        "event" to "error",
                        "message" to "Could not connect to host: ${e.message}",
                    ),
                )
                mainHandler.post {
                    try {
                        result.error("CONNECT_FAILED", e.message, null)
                    } catch (_: IllegalStateException) {
                    }
                }
            }
        }
    }

    private fun readLoop(conn: ClientConnection, isHostReader: Boolean) {
        try {
            val reader = BufferedReader(
                InputStreamReader(conn.socket.inputStream, Charsets.UTF_8),
            )
            while (true) {
                val line = reader.readLine() ?: break
                emit(
                    mapOf(
                        "event" to "messageReceived",
                        "senderId" to conn.id,
                        "line" to line,
                    ),
                )
            }
        } catch (_: IOException) {
            // Connection closed cleanly or dropped.
        } finally {
            conn.closeQuietly()
            if (isHostReader) {
                clientSockets.remove(conn.id)
                emit(mapOf("event" to "clientDisconnected", "clientId" to conn.id))
            } else if (hostConnection === conn) {
                hostConnection = null
                emit(mapOf("event" to "disconnectedFromHost"))
            }
        }
    }

    private fun sendToClient(clientId: String, line: String, result: MethodChannel.Result) {
        val conn = clientSockets[clientId]
        if (conn == null) {
            result.success(null)
            return
        }
        ioExecutor.execute {
            try {
                conn.writeLine(line)
            } catch (_: IOException) {
                conn.closeQuietly()
                clientSockets.remove(clientId)
                emit(mapOf("event" to "clientDisconnected", "clientId" to clientId))
            }
        }
        result.success(null)
    }

    private fun sendToHost(line: String, result: MethodChannel.Result) {
        val conn = hostConnection
        if (conn == null) {
            result.success(null)
            return
        }
        ioExecutor.execute {
            try {
                conn.writeLine(line)
            } catch (_: IOException) {
                conn.closeQuietly()
                if (hostConnection === conn) {
                    hostConnection = null
                    emit(mapOf("event" to "disconnectedFromHost"))
                }
            }
        }
        result.success(null)
    }

    private fun stopHostInternal() {
        hosting = false
        try {
            serverSocket?.close()
        } catch (_: IOException) {
        }
        serverSocket = null
        clientSockets.values.forEach { it.closeQuietly() }
        clientSockets.clear()
    }

    private fun disconnectInternal() {
        hostConnection?.closeQuietly()
        hostConnection = null
    }

    fun dispose() {
        stopHostInternal()
        disconnectInternal()
        if (receiverRegistered) {
            try {
                activity.unregisterReceiver(discoveryReceiver)
            } catch (_: IllegalArgumentException) {
            }
            receiverRegistered = false
        }
        ioExecutor.shutdownNow()
    }
}
