package com.example.shopagent_app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.shopagent_app/wake_word"
    private val TAG = "MainActivity"
    private var wakeWordReceiver: BroadcastReceiver? = null
    private val OVERLAY_PERMISSION_REQUEST_CODE = 1234
    private val BATTERY_OPTIMIZATION_REQUEST_CODE = 5678
    private val SCREEN_CAPTURE_REQUEST_CODE = 1001
    private lateinit var methodChannel: MethodChannel
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        // Initialize method channel
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startBackgroundService" -> {
                    Log.d(TAG, "Starting background service")
                    val accessKey = call.argument<String>("accessKey") ?: ""
                    val serviceIntent = Intent(this, WakeWordService::class.java)
                    serviceIntent.putExtra("accessKey", accessKey)
                    
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(serviceIntent)
                    } else {
                        startService(serviceIntent)
                    }
                    result.success(null)
                }
                "stopBackgroundService" -> {
                    Log.d(TAG, "Stopping background service")
                    stopService(Intent(this, WakeWordService::class.java))
                    result.success(null)
                }
                "wakeWordDetected" -> {
                    Log.d(TAG, "Wake word detected - initiating screenshot capture")
                    // Check if screenshot has already been taken
                    if (!WakeWordService.screenshotTaken) {
                        Log.d(TAG, "Screenshot not taken yet, capturing now")
                        val success = ScreenCaptureManager.getInstance().captureScreenshot(this)
                        WakeWordService.screenshotTaken = success
                        Log.d(TAG, "Screenshot capture result: $success")
                        result.success(success)
                    } else {
                        Log.d(TAG, "Screenshot already taken, skipping capture")
                        result.success(true)
                    }
                }
                "checkOverlayPermission" -> {
                    val hasPermission = checkOverlayPermission()
                    result.success(hasPermission)
                }
                "requestOverlayPermission" -> {
                    requestOverlayPermission()
                    result.success(null)
                }
                "checkBatteryOptimization" -> {
                    val isExempt = checkBatteryOptimization()
                    result.success(isExempt)
                }
                "requestBatteryOptimization" -> {
                    requestBatteryOptimization()
                    result.success(null)
                }
                "requestScreenCapturePermission" -> {
                    requestScreenCapturePermission()
                    result.success(null)
                }
                "getLatestScreenshotPath" -> {
                    val path = ScreenCaptureManager.getTimestampedScreenshotPath(this)
                    result.success(path)
                }
                else -> result.notImplemented()
            }
        }
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Register broadcast receiver for wake word detection
        wakeWordReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == "com.example.shopagent_app.WAKE_WORD_DETECTED") {
                    Log.d(TAG, "Wake word broadcast received in MainActivity")
                    
                    // Check if screenshot has already been taken by the service
                    val screenshotTaken = intent.getBooleanExtra("screenshot_taken", false)
                    Log.d(TAG, "Screenshot taken according to intent: $screenshotTaken")
                    
                    // Notify Flutter side to bring app to foreground
                    methodChannel.invokeMethod("onWakeWordDetected", null)
                }
            }
        }
        
        // Register the receiver
        registerReceiver(wakeWordReceiver, IntentFilter("com.example.shopagent_app.WAKE_WORD_DETECTED"))
        
        // Check and request permissions on first launch
        checkAndRequestPermissions()
    }
    
    private fun checkAndRequestPermissions() {
        // Check and request overlay permission if needed
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            Log.d(TAG, "Requesting overlay permission")
            requestOverlayPermission()
        }
        
        // Check and request battery optimization exemption if needed
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!powerManager.isIgnoringBatteryOptimizations(packageName)) {
                Log.d(TAG, "Requesting battery optimization exemption")
                requestBatteryOptimization()
            }
        }
        
        // Request screen capture permission
        if (!ScreenCaptureManager.getInstance().hasMediaProjectionData()) {
            Log.d(TAG, "Requesting screen capture permission")
            requestScreenCapturePermission()
        }
    }
    
    private fun checkOverlayPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }
    
    private fun requestOverlayPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivityForResult(intent, OVERLAY_PERMISSION_REQUEST_CODE)
        }
    }
    
    private fun checkBatteryOptimization(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            return powerManager.isIgnoringBatteryOptimizations(packageName)
        }
        return true
    }
    
    private fun requestBatteryOptimization() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName")
            )
            startActivityForResult(intent, BATTERY_OPTIMIZATION_REQUEST_CODE)
        }
    }
    
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        
        when (requestCode) {
            OVERLAY_PERMISSION_REQUEST_CODE -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    if (Settings.canDrawOverlays(this)) {
                        Log.d(TAG, "Overlay permission granted")
                        
                        // Check battery optimization after overlay permission
                        if (!checkBatteryOptimization()) {
                            requestBatteryOptimization()
                        }
                    } else {
                        Log.d(TAG, "Overlay permission denied")
                    }
                }
            }
            BATTERY_OPTIMIZATION_REQUEST_CODE -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
                    if (powerManager.isIgnoringBatteryOptimizations(packageName)) {
                        Log.d(TAG, "Battery optimization exemption granted")
                    } else {
                        Log.d(TAG, "Battery optimization exemption denied")
                    }
                }
            }
            SCREEN_CAPTURE_REQUEST_CODE -> {
                Log.d(TAG, "Received result for SCREEN_CAPTURE_REQUEST_CODE, resultCode=$resultCode, data=${data != null}")
                if (resultCode == Activity.RESULT_OK && data != null) {
                    Log.d(TAG, "Screen capture permission granted")
                    // Store the media projection data for later use
                    ScreenCaptureManager.getInstance().setMediaProjectionData(resultCode, data)
                    
                    // Log success
                    Log.d(TAG, "Media projection data set successfully")
                    
                    // Verify the data was set correctly
                    if (ScreenCaptureManager.getInstance().hasMediaProjectionData()) {
                        Log.d(TAG, "Media projection data verification successful")
                    } else {
                        Log.e(TAG, "Media projection data verification failed!")
                    }
                } else {
                    Log.d(TAG, "Screen capture permission denied or cancelled by user")
                }
            }
        }
    }
    
    override fun onDestroy() {
        super.onDestroy()
        // Unregister the receiver
        wakeWordReceiver?.let {
            unregisterReceiver(it)
            wakeWordReceiver = null
        }
        
        // Make sure the service is stopped when app is destroyed
        stopService(Intent(this, WakeWordService::class.java))
        
        // Force stop any voice processors
        VoiceProcessorManager.stopVoiceProcessor()
    }
    
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        Log.d(TAG, "onNewIntent called")
        setIntent(intent)
    }
    
    /**
     * Request permission to capture the screen
     */
    private fun requestScreenCapturePermission() {
        Log.d(TAG, "requestScreenCapturePermission() called")
        val mediaProjectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        try {
            Log.d(TAG, "Creating screen capture intent")
            val intent = mediaProjectionManager.createScreenCaptureIntent()
            Log.d(TAG, "Starting activity for result with screen capture intent")
            startActivityForResult(intent, SCREEN_CAPTURE_REQUEST_CODE)
        } catch (e: Exception) {
            Log.e(TAG, "Error requesting screen capture permission", e)
        }
    }
    
    companion object {
        private const val TAG = "MainActivity"
    }
}
