package com.example.shopagent_app

import android.app.*
import android.content.Intent
import android.os.IBinder
import android.os.Build
import androidx.core.app.NotificationCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugins.GeneratedPluginRegistrant
import android.media.AudioManager
import android.media.AudioFocusRequest
import android.os.Environment
import java.io.File
import android.os.Handler
import android.os.Looper
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class WakeWordService : Service() {
    private val CHANNEL_ID = "WakeWordServiceChannel"
    private val NOTIFICATION_ID = 1
    private val TAG = "WakeWordService"
    private lateinit var methodChannel: MethodChannel
    private lateinit var flutterEngine: FlutterEngine

    companion object {
        // Static flag to indicate if a screenshot has been taken
        @JvmStatic
        var screenshotTaken = false
    }

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "Service onCreate called")
        createNotificationChannel()
        
        // Initialize Flutter engine for background execution
        flutterEngine = FlutterEngine(this)
        
        // Register plugins
        try {
            flutterEngine.plugins.add(ai.picovoice.flutter.porcupine.PorcupinePlugin())
        } catch (e: Exception) {
            Log.e(TAG, "Failed to register Porcupine plugin: ${e.message}")
        }
        
        // Load the entrypoint
        val dartEntrypoint = DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
            "backgroundWakeWordEntrypoint"
        )
        flutterEngine.dartExecutor.executeDartEntrypoint(dartEntrypoint)
        
        // Cache the engine for later use
        FlutterEngineCache.getInstance().put("wake_word_engine", flutterEngine)
        
        // Set up method channel
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.shopagent_app/wake_word")
        
        // Set up method call handler
        initMethodChannel()
    }

    private fun initMethodChannel() {
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "wakeWordDetected" -> {
                    Log.d(TAG, "Wake word detected in background! - CAPTURING SCREENSHOT BEFORE FOREGROUND")
                    
                    // Reset the screenshot taken flag
                    screenshotTaken = false
                    
                    // IMPORTANT: First capture the screenshot while still in background - SYNCHRONOUSLY
                    val captureSuccess = captureScreenshotInBackground()
                    
                    // Set the flag to indicate a screenshot has been taken
                    screenshotTaken = captureSuccess
                    Log.d(TAG, "Screenshot capture completed with success=$captureSuccess, flag set to $screenshotTaken")
                    
                    // After screenshot is captured, notify MainActivity to bring app to foreground
                    Log.d(TAG, "Sending wake word broadcast to MainActivity after screenshot capture")
                    val intent = Intent("com.example.shopagent_app.WAKE_WORD_DETECTED")
                    intent.putExtra("screenshot_taken", captureSuccess)
                    sendBroadcast(intent)
                    Log.d(TAG, "Wake word broadcast sent with screenshot_taken=$captureSuccess")
                    
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun captureScreenshotInBackground(): Boolean {
        Log.d(TAG, "Capturing screenshot while app is in background - SYNCHRONOUSLY")
        
        var captureSuccess = false
        try {
            // Create a latch to wait for the capture to complete
            val captureLatch = CountDownLatch(1)
            
            if (ScreenCaptureManager.getInstance().hasMediaProjectionData()) {
                Log.d(TAG, "Media projection data available, capturing screenshot")
                
                // Start the service with capture-once flag and timestamp
                val serviceIntent = Intent(this, ScreenCaptureService::class.java)
                serviceIntent.putExtra("resultCode", ScreenCaptureManager.getInstance().getResultCode())
                serviceIntent.putExtra("resultData", ScreenCaptureManager.getInstance().getResultData())
                serviceIntent.putExtra("action", "capture_once")
                serviceIntent.putExtra("timestamp", System.currentTimeMillis().toString())
                
                Log.d(TAG, "Starting service with action: capture_once")
                
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    Log.d(TAG, "Using startForegroundService")
                    startForegroundService(serviceIntent)
                } else {
                    Log.d(TAG, "Using startService")
                    startService(serviceIntent)
                }
                
                Log.d(TAG, "Waiting for screenshot capture to complete...")
                
                // Wait for up to 3 seconds for the capture to complete
                Thread.sleep(3000)
                
                // Check if the file exists and has content
                val screenshotFile = File(ScreenCaptureManager.getTimestampedScreenshotPath(this))
                captureSuccess = screenshotFile.exists() && screenshotFile.length() > 0
                Log.d(TAG, "Screenshot file exists: $captureSuccess, size: ${if (captureSuccess) screenshotFile.length() else 0} bytes")
            } else {
                Log.e(TAG, "No media projection data available in WakeWordService")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error capturing screenshot from WakeWordService", e)
        }
        
        return captureSuccess
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "Service onStartCommand called")
        val notification = createNotification()
        startForeground(NOTIFICATION_ID, notification)
        
        // Get the access key from the intent
        val accessKey = intent?.getStringExtra("accessKey") ?: ""
        
        // Start wake word detection with the access key
        methodChannel.invokeMethod("startWakeWordDetection", mapOf("accessKey" to accessKey))
        
        return START_STICKY
    }

    private fun createNotification(): Notification {
        // Create an intent that will bring the existing activity to the foreground
        val notificationIntent = Intent(this, MainActivity::class.java)
        // Add these flags to prevent creating a new instance
        notificationIntent.flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        
        val pendingIntent = PendingIntent.getActivity(
            this, 0, notificationIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("ShopAgent")
            .setContentText("Listening for wake word")
            .setSmallIcon(R.drawable.ic_mic)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val serviceChannel = NotificationChannel(
                CHANNEL_ID,
                "Wake Word Service Channel",
                NotificationManager.IMPORTANCE_LOW
            )
            serviceChannel.description = "Used for wake word detection in background"
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(serviceChannel)
        }
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    override fun onDestroy() {
        Log.d(TAG, "Service onDestroy called")
        
        try {
            // Reset the screenshot taken flag
            screenshotTaken = false
            
            // Force stop all audio processing
            methodChannel.invokeMethod("forceStopProcessing", null)
            
            // Give time for cleanup
            Thread.sleep(200)
            
            // Force stop voice processor directly
            VoiceProcessorManager.stopVoiceProcessor()
            
            // Destroy the Flutter engine to prevent further messages
            try {
                // Remove the method channel handler first
                methodChannel.setMethodCallHandler(null)
                
                // Then destroy the engine
                flutterEngine.destroy()
                Log.d(TAG, "Flutter engine destroyed")
                
                // Force garbage collection
                System.gc()
            } catch (e: Exception) {
                Log.e(TAG, "Error destroying Flutter engine: ${e.message}")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping processing: ${e.message}")
        }
        
        // Make sure we're stopping the service properly
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            stopForeground(true)
        }
        stopSelf()
        
        super.onDestroy()
    }
}