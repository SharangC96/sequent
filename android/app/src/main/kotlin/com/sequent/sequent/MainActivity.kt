package com.sequent.sequent

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var bluetoothBridge: BluetoothBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = BluetoothBridge(this)
        bluetoothBridge = bridge

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sequent/bluetooth")
            .setMethodCallHandler(bridge)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sequent/bluetooth_events")
            .setStreamHandler(bridge)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (bluetoothBridge?.onActivityResult(requestCode, resultCode) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (bluetoothBridge?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        bluetoothBridge?.dispose()
        bluetoothBridge = null
        super.onDestroy()
    }
}
