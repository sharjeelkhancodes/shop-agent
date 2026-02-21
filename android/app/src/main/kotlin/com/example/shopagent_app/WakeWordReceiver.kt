package com.example.shopagent_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * BroadcastReceiver for handling wake word detection events.
 * This receiver can be triggered by the background service or other components
 * to bring the app to the foreground when a wake word is detected.
 */
class WakeWordReceiver : BroadcastReceiver() {
    private val TAG = "WakeWordReceiver"
    
    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Wake word broadcast received: ${intent.action}")
        
        if (intent.action == "com.example.shopagent_app.WAKE_WORD_DETECTED") {
            // Launch the main activity with the wake word flag
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = "com.example.shopagent_app.WAKE_WORD_DETECTED"
                putExtra("from_wake_word", true)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or 
                         Intent.FLAG_ACTIVITY_CLEAR_TOP or
                         Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            
            Log.d(TAG, "Launching main activity from wake word receiver")
            context.startActivity(launchIntent)
        }
    }
} 