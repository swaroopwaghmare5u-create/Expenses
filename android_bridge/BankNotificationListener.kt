package com.paisa.lite

import android.content.Intent
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * OS-dispatched NotificationListenerService (0% background polling, 0 battery drain).
 * Android invokes onNotificationPosted only when a notification arrives.
 */
class BankNotificationListener : NotificationListenerService() {
    companion object {
        const val ACTION_BANK_ALERT = "com.paisa.lite.ACTION_BANK_ALERT"
        const val EXTRA_ALERT_TEXT = "alert_text"

        private val WATCHED_KEYWORDS = listOf(
            "debited", "credited", "upi", "spent", "paid", "a/c", "card"
        )
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val extras = sbn?.notification?.extras ?: return
        val title = extras.getCharSequence("android.title")?.toString().orEmpty()
        val text = extras.getCharSequence("android.text")?.toString().orEmpty()
        val combined = "$title $text".trim()
        val lower = combined.lowercase()
        if (combined.isEmpty() || WATCHED_KEYWORDS.none { lower.contains(it) }) return

        val intent = Intent(ACTION_BANK_ALERT).apply {
            setPackage(packageName)
            putExtra(EXTRA_ALERT_TEXT, combined)
        }
        sendBroadcast(intent)
    }
}
