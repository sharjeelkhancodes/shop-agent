package com.example.shopagent_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.res.Resources
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import android.view.Display
import android.view.OrientationEventListener
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.CountDownLatch

class ScreenCaptureService : Service() {
    private val TAG = "ScreenCaptureService"
    private val CHANNEL_ID = "ScreenCaptureServiceChannel"
    private val NOTIFICATION_ID = 2
    private val VIRTUAL_DISPLAY_NAME = "shopagent_screencap"
    
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var handler: Handler? = null
    private var orientationChangeCallback: OrientationChangeCallback? = null
    
    private var width = 0
    private var height = 0
    private var density = 0
    private var rotation = 0
    private var display: Display? = null
    
    // For synchronous capture
    private var captureCompleteLatch: CountDownLatch? = null
    private var captureSuccess = false
    
    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "ScreenCaptureService onCreate")
        
        // Create notification channel
        createNotificationChannel()
        
        // Start handler thread
        Thread {
            Looper.prepare()
            handler = Handler(Looper.myLooper()!!)
            Looper.loop()
        }.start()
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "ScreenCaptureService onStartCommand with flags=$flags, startId=$startId")
        
        // Start as foreground service with notification
        startForeground(NOTIFICATION_ID, createNotification())
        Log.d(TAG, "Started as foreground service")
        
        val action = intent?.getStringExtra("action")
        Log.d(TAG, "Action: $action")
        
        when (action) {
            "start" -> {
                Log.d(TAG, "Processing 'start' action")
                // Initialize media projection
                val resultCode = intent.getIntExtra("resultCode", 0)
                val resultData = intent.getParcelableExtra<Intent>("resultData")
                
                Log.d(TAG, "Result code: $resultCode, Result data null? ${resultData == null}")
                
                if (resultCode != 0 && resultData != null) {
                    Log.d(TAG, "Initializing media projection and creating virtual display")
                    initMediaProjection(resultCode, resultData)
                    createVirtualDisplay()
                } else {
                    Log.e(TAG, "Invalid result code or data")
                    stopSelf()
                }
            }
            "capture_once" -> {
                Log.d(TAG, "Processing 'capture_once' action")
                // Initialize media projection if needed
                val resultCode = intent.getIntExtra("resultCode", 0)
                val resultData = intent.getParcelableExtra<Intent>("resultData")
                
                Log.d(TAG, "Result code: $resultCode, Result data null? ${resultData == null}")
                
                if (resultCode != 0 && resultData != null) {
                    Log.d(TAG, "Creating latch for synchronous capture")
                    // Create a latch for synchronous capture
                    captureCompleteLatch = CountDownLatch(1)
                    captureSuccess = false
                    
                    Log.d(TAG, "Initializing media projection and creating virtual display")
                    initMediaProjection(resultCode, resultData)
                    createVirtualDisplay()
                    
                    // Take a screenshot with a delay to allow the virtual display to initialize
                    Log.d(TAG, "Posting screenshot capture task to handler with delay")
                    handler?.postDelayed({
                        captureScreenshot()
                    }, 500) // 500ms delay
                    
                    // Wait for capture to complete
                    try {
                        Log.d(TAG, "Waiting for capture to complete")
                        captureCompleteLatch?.await()
                        Log.d(TAG, "Capture completed, success=$captureSuccess")
                    } catch (e: InterruptedException) {
                        Log.e(TAG, "Screenshot capture interrupted", e)
                    }
                    
                    // Clean up
                    Log.d(TAG, "Stopping media projection and service")
                    stopMediaProjection()
                    stopSelf()
                } else {
                    Log.e(TAG, "Invalid result code or data")
                    stopSelf()
                }
            }
            "stop" -> {
                Log.d(TAG, "Processing 'stop' action")
                stopMediaProjection()
                stopSelf()
            }
            else -> {
                Log.e(TAG, "Unknown action: $action")
                stopSelf()
            }
        }
        
        return START_NOT_STICKY
    }
    
    private fun initMediaProjection(resultCode: Int, resultData: Intent) {
        if (mediaProjection == null) {
            val mediaProjectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            mediaProjection = mediaProjectionManager.getMediaProjection(resultCode, resultData)
            
            if (mediaProjection != null) {
                // Get display metrics
                density = Resources.getSystem().displayMetrics.densityDpi
                val windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                display = windowManager.defaultDisplay
                rotation = display?.rotation ?: 0
                
                // Register orientation change callback
                orientationChangeCallback = OrientationChangeCallback(this)
                if (orientationChangeCallback?.canDetectOrientation() == true) {
                    orientationChangeCallback?.enable()
                }
                
                // Register media projection stop callback
                mediaProjection?.registerCallback(MediaProjectionStopCallback(), handler)
            } else {
                Log.e(TAG, "Failed to get MediaProjection")
            }
        }
    }
    
    private fun createVirtualDisplay() {
        // Get width and height
        width = Resources.getSystem().displayMetrics.widthPixels
        height = Resources.getSystem().displayMetrics.heightPixels
        
        // Create ImageReader
        imageReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        
        // Create virtual display
        virtualDisplay = mediaProjection?.createVirtualDisplay(
            VIRTUAL_DISPLAY_NAME,
            width,
            height,
            density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            imageReader?.surface,
            null,
            handler
        )
        
        // Set image available listener
        imageReader?.setOnImageAvailableListener(ImageAvailableListener(), handler)
    }
    
    private fun captureScreenshot() {
        Log.d(TAG, "captureScreenshot() called")
        try {
            // Check if ImageReader is initialized
            if (imageReader == null) {
                Log.e(TAG, "ImageReader is null, cannot capture screenshot")
                captureSuccess = false
                captureCompleteLatch?.countDown()
                return
            }
            
            // Get the latest image
            Log.d(TAG, "Acquiring latest image from ImageReader")
            val image = imageReader?.acquireLatestImage()
            
            if (image != null) {
                Log.d(TAG, "Image acquired, dimensions: ${image.width}x${image.height}, format: ${image.format}")
                
                // Get image details
                Log.d(TAG, "Image has ${image.planes.size} planes")
                val plane = image.planes[0]
                Log.d(TAG, "Image details: pixelStride=${plane.pixelStride}, rowStride=${plane.rowStride}, rowPadding=${plane.rowStride - plane.pixelStride * image.width}")
                
                // Create bitmap
                val pixelStride = plane.pixelStride
                val rowStride = plane.rowStride
                val rowPadding = rowStride - pixelStride * image.width
                val bitmap = Bitmap.createBitmap(
                    image.width + rowPadding / pixelStride,
                    image.height,
                    Bitmap.Config.ARGB_8888
                )
                Log.d(TAG, "Creating bitmap with dimensions: ${bitmap.width}x${bitmap.height}")
                
                // Copy image data to bitmap
                bitmap.copyPixelsFromBuffer(plane.buffer)
                Log.d(TAG, "Bitmap created successfully")
                
                try {
                    // Save bitmap to file using timestamped filename
                    val screenshotPath = ScreenCaptureManager.getTimestampedScreenshotPath(this)
                    val appScreenshotFile = File(screenshotPath)
                    
                    // Ensure parent directory exists
                    if (appScreenshotFile.parentFile?.exists() != true) {
                        val dirCreated = appScreenshotFile.parentFile?.mkdirs() ?: false
                        Log.d(TAG, "Created parent directory: $dirCreated")
                    }
                    
                    Log.d(TAG, "Saving bitmap to app directory: ${appScreenshotFile.absolutePath}")
                    FileOutputStream(appScreenshotFile).use { fos ->
                        bitmap.compress(Bitmap.CompressFormat.JPEG, 90, fos)
                        fos.flush()
                        Log.d(TAG, "Screenshot saved to app directory: ${appScreenshotFile.absolutePath}")
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error saving screenshot", e)
                    captureSuccess = false
                } finally {
                    // Clean up
                    Log.d(TAG, "Cleaning up resources")
                    bitmap.recycle()
                    image.close()
                    
                    // Signal completion
                    captureSuccess = true
                    Log.d(TAG, "Screenshot capture completed successfully")
                    captureCompleteLatch?.countDown()
                }
            } else {
                Log.e(TAG, "Failed to acquire image from ImageReader")
                captureSuccess = false
                captureCompleteLatch?.countDown()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error capturing screenshot", e)
            captureSuccess = false
            captureCompleteLatch?.countDown()
        }
    }
    
    private fun stopMediaProjection() {
        try {
            // Clean up virtual display
            virtualDisplay?.release()
            virtualDisplay = null
            
            // Clean up image reader
            imageReader?.setOnImageAvailableListener(null, null)
            imageReader?.close()
            imageReader = null
            
            // Disable orientation callback
            orientationChangeCallback?.disable()
            orientationChangeCallback = null
            
            // Stop media projection
            mediaProjection?.stop()
            mediaProjection = null
            
            Log.d(TAG, "MediaProjection stopped")
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping media projection", e)
        }
    }
    
    private fun createNotification(): Notification {
        val notificationIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            notificationIntent,
            PendingIntent.FLAG_IMMUTABLE
        )
        
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Screen Capture")
            .setContentText("Capturing screen content")
            .setSmallIcon(R.drawable.ic_mic) // Reuse existing icon
            .setContentIntent(pendingIntent)
            .build()
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val serviceChannel = NotificationChannel(
                CHANNEL_ID,
                "Screen Capture Service Channel",
                NotificationManager.IMPORTANCE_LOW
            )
            serviceChannel.description = "Used for screen capture service"
            
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(serviceChannel)
        }
    }
    
    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
    
    override fun onDestroy() {
        super.onDestroy()
        Log.d(TAG, "ScreenCaptureService onDestroy")
        stopMediaProjection()
        handler?.looper?.quit()
        handler = null
    }
    
    /**
     * Listener for orientation changes
     */
    private inner class OrientationChangeCallback(context: Context) : OrientationEventListener(context) {
        override fun onOrientationChanged(orientation: Int) {
            val newRotation = display?.rotation ?: 0
            if (newRotation != rotation) {
                rotation = newRotation
                
                try {
                    // Clean up
                    virtualDisplay?.release()
                    
                    // Re-create virtual display
                    createVirtualDisplay()
                } catch (e: Exception) {
                    Log.e(TAG, "Error handling orientation change", e)
                }
            }
        }
    }
    
    /**
     * Listener for image availability
     */
    private inner class ImageAvailableListener : ImageReader.OnImageAvailableListener {
        override fun onImageAvailable(reader: ImageReader) {
            // Only capture when explicitly requested
            // The actual capture is handled in captureScreenshot()
        }
    }
    
    /**
     * Callback for media projection stop
     */
    private inner class MediaProjectionStopCallback : MediaProjection.Callback() {
        override fun onStop() {
            Log.d(TAG, "MediaProjection stopped")
            handler?.post {
                virtualDisplay?.release()
                imageReader?.setOnImageAvailableListener(null, null)
                orientationChangeCallback?.disable()
            }
        }
    }
} 