package com.paisa.lite

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var captureChannel: MethodChannel? = null

    private val alertReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val text = intent?.getStringExtra(BankNotificationListener.EXTRA_ALERT_TEXT) ?: return
            captureChannel?.invokeMethod("onBankAlert", text)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.paisa.lite/sms_capture"
        )
        val filter = IntentFilter(BankNotificationListener.ACTION_BANK_ALERT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(alertReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(alertReceiver, filter)
        }
    }

    override fun onDestroy() {
        unregisterReceiver(alertReceiver)
        super.onDestroy()
    }
}
