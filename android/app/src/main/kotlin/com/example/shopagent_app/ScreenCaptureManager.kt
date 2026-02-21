package com.example.shopagent_app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Environment
import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Manager class for handling screen capture functionality.
 * This class provides methods to start and stop screen capture and maintains the MediaProjection instance.
 */
class ScreenCaptureManager private constructor() {
    private val TAG = "ScreenCaptureManager"
    
    private var mediaProjection: MediaProjection? = null
    private var resultCode: Int = Activity.RESULT_CANCELED
    private var resultData: Intent? = null
    
    companion object {
        private var instance: ScreenCaptureManager? = null
        private const val REQUEST_CODE = 1001
        
        // Path where the screenshot will be saved
        private const val SCREENSHOT_FILE_NAME = "new_screenshot.jpg"
        
        @JvmStatic
        fun getInstance(): ScreenCaptureManager {
            if (instance == null) {
                instance = ScreenCaptureManager()
            }
            return instance!!
        }
        
        @JvmStatic
        fun getScreenshotPath(context: Context): String {
            val externalFilesDir = context.getExternalFilesDir(null)
            val path = "${externalFilesDir?.absolutePath}/screenshots/$SCREENSHOT_FILE_NAME"
            Log.d("ScreenCaptureManager", "Screenshot path: $path")
            return path
        }
        
        @JvmStatic
        fun getTimestampedScreenshotPath(context: Context): String {
            val externalFilesDir = context.getExternalFilesDir(null)
            val filename = "latest_screenshot.jpg"
            val path = "${externalFilesDir?.absolutePath}/screenshots/$filename"
            Log.d("ScreenCaptureManager", "Screenshot path: $path")
            return path
        }
    }
    
    /**
     * Initialize the MediaProjection with result data from permission request
     */
    fun setMediaProjectionData(resultCode: Int, resultData: Intent) {
        this.resultCode = resultCode
        this.resultData = resultData
        Log.d(TAG, "Media projection data set")
    }
    
    /**
     * Get the result code for MediaProjection
     */
    fun getResultCode(): Int {
        return resultCode
    }
    
    /**
     * Get the result data for MediaProjection
     */
    fun getResultData(): Intent? {
        return resultData
    }
    
    /**
     * Check if the MediaProjection data is available
     */
    fun hasMediaProjectionData(): Boolean {
        return resultCode != Activity.RESULT_CANCELED && resultData != null
    }
    
    /**
     * Request permission to capture the screen
     */
    fun requestCapturePermission(activity: Activity) {
        val mediaProjectionManager = activity.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        activity.startActivityForResult(mediaProjectionManager.createScreenCaptureIntent(), REQUEST_CODE)
    }
    
    /**
     * Start the screen capture service
     */
    fun startScreenCapture(context: Context) {
        if (!hasMediaProjectionData()) {
            Log.e(TAG, "Cannot start screen capture: No media projection data available")
            return
        }
        
        // Create screenshots directory if it doesn't exist
        createScreenshotsDirectory(context)
        
        // Start the service
        val serviceIntent = Intent(context, ScreenCaptureService::class.java)
        serviceIntent.putExtra("resultCode", resultCode)
        serviceIntent.putExtra("resultData", resultData)
        serviceIntent.putExtra("action", "start")
        
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }
        
        Log.d(TAG, "Screen capture service started")
    }
    
    /**
     * Stop the screen capture service
     */
    fun stopScreenCapture(context: Context) {
        val serviceIntent = Intent(context, ScreenCaptureService::class.java)
        serviceIntent.putExtra("action", "stop")
        context.startService(serviceIntent)
        Log.d(TAG, "Screen capture service stopped")
    }
    
    /**
     * Take a single screenshot
     */
    fun captureScreenshot(context: Context): Boolean {
        Log.d(TAG, "captureScreenshot() called")
        
        if (!hasMediaProjectionData()) {
            Log.e(TAG, "Cannot capture screenshot: No media projection data available")
            return false
        }
        
        // Create screenshots directory if it doesn't exist
        createScreenshotsDirectory(context)
        
        // Start the service with capture-once flag
        val serviceIntent = Intent(context, ScreenCaptureService::class.java)
        serviceIntent.putExtra("resultCode", resultCode)
        serviceIntent.putExtra("resultData", resultData)
        serviceIntent.putExtra("action", "capture_once")
        
        Log.d(TAG, "Starting service with action: capture_once, resultCode: $resultCode")
        
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            Log.d(TAG, "Using startForegroundService")
            context.startForegroundService(serviceIntent)
        } else {
            Log.d(TAG, "Using startService")
            context.startService(serviceIntent)
        }
        
        Log.d(TAG, "Screenshot capture requested")
        return true
    }
    
    /**
     * Create the screenshots directory if it doesn't exist
     */
    fun createScreenshotsDirectory(context: Context) {
        Log.d(TAG, "createScreenshotsDirectory() called")
        
        val externalFilesDir = context.getExternalFilesDir(null)
        if (externalFilesDir != null) {
            Log.d(TAG, "External files dir: ${externalFilesDir.absolutePath}")
            
            val screenshotsDir = File("${externalFilesDir.absolutePath}/screenshots/")
            Log.d(TAG, "Screenshots dir path: ${screenshotsDir.absolutePath}")
            
            if (!screenshotsDir.exists()) {
                Log.d(TAG, "Screenshots directory doesn't exist, creating it")
                val success = screenshotsDir.mkdirs()
                if (!success) {
                    Log.e(TAG, "Failed to create screenshots directory")
                } else {
                    Log.d(TAG, "Screenshots directory created successfully")
                    
                    // Check if directory is writable
                    if (screenshotsDir.canWrite()) {
                        Log.d(TAG, "Screenshots directory is writable")
                    } else {
                        Log.e(TAG, "Screenshots directory is not writable!")
                    }
                }
            } else {
                Log.d(TAG, "Screenshots directory already exists")
                
                // Check if directory is writable
                if (screenshotsDir.canWrite()) {
                    Log.d(TAG, "Screenshots directory is writable")
                } else {
                    Log.e(TAG, "Screenshots directory is not writable!")
                }
            }
        } else {
            Log.e(TAG, "External files directory is null")
        }
        
        // Also try to create a directory in the Download folder as a fallback
        try {
            val downloadDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            Log.d(TAG, "Download directory: ${downloadDir.absolutePath}")
            if (!downloadDir.exists()) {
                val success = downloadDir.mkdirs()
                Log.d(TAG, "Created download directory: $success")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error accessing download directory", e)
        }
    }
    
    /**
     * Create a test screenshot with a simple bitmap
     * This is useful for testing when media projection is not available
     */
    fun createTestScreenshot(context: Context): Boolean {
        Log.d(TAG, "createTestScreenshot() called")
        
        try {
            // Create screenshots directory if it doesn't exist
            createScreenshotsDirectory(context)
            
            // Create a simple bitmap
            val width = 800
            val height = 600
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            
            // Fill with a color
            val canvas = Canvas(bitmap)
            canvas.drawColor(Color.BLUE)
            
            // Add some text
            val paint = Paint()
            paint.color = Color.WHITE
            paint.textSize = 50f
            canvas.drawText("Test Screenshot", 100f, 100f, paint)
            canvas.drawText("Created at: ${Date()}", 100f, 200f, paint)
            
            // Save to app's directory
            try {
                val screenshotFile = File(getScreenshotPath(context))
                
                // Ensure parent directory exists
                if (screenshotFile.parentFile?.exists() != true) {
                    val dirCreated = screenshotFile.parentFile?.mkdirs() ?: false
                    Log.d(TAG, "Created parent directory: $dirCreated")
                }
                
                Log.d(TAG, "Saving test bitmap to app directory: ${screenshotFile.absolutePath}")
                FileOutputStream(screenshotFile).use { fos ->
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 90, fos)
                    fos.flush()
                    Log.d(TAG, "Test screenshot saved to app directory: ${screenshotFile.absolutePath}")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error saving test screenshot to app directory", e)
                
                // Try to save to Downloads as fallback
                try {
                    val downloadDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                    val downloadFile = File(downloadDir, "latest_screenshot.jpg")
                    
                    Log.d(TAG, "Trying fallback: Saving test bitmap to Downloads: ${downloadFile.absolutePath}")
                    FileOutputStream(downloadFile).use { fos ->
                        bitmap.compress(Bitmap.CompressFormat.JPEG, 90, fos)
                        fos.flush()
                        Log.d(TAG, "Test screenshot saved to Downloads directory: ${downloadFile.absolutePath}")
                    }
                } catch (e2: Exception) {
                    Log.e(TAG, "Error saving test screenshot to Downloads directory", e2)
                    return false
                }
            }
            
            // Clean up
            bitmap.recycle()
            return true
        } catch (e: Exception) {
            Log.e(TAG, "Error creating test screenshot", e)
            return false
        }
    }
} 