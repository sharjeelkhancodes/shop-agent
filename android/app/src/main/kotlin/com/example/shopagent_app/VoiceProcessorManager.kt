package com.example.shopagent_app

import android.util.Log
import android.os.Process

class VoiceProcessorManager {
    companion object {
        private const val TAG = "VoiceProcessorManager"

        fun stopVoiceProcessor() {
            try {
                // Try to find and stop the voice processor plugin
                val voiceProcessorClass = Class.forName("ai.picovoice.flutter.voiceprocessor.FlutterVoiceProcessorPlugin")
                
                // Look for any static fields that might hold the instance
                val classFields = voiceProcessorClass.declaredFields
                for (field in classFields) {
                    field.isAccessible = true
                    try {
                        val instance = field.get(null)
                        if (instance != null) {
                            // Try to find a method to stop processing
                            val methods = voiceProcessorClass.declaredMethods
                            for (method in methods) {
                                if (method.name.lowercase().contains("stop") || 
                                    method.name.lowercase().contains("release") ||
                                    method.name.lowercase().contains("destroy") ||
                                    method.name.lowercase().contains("dispose")) {
                                    method.isAccessible = true
                                    try {
                                        method.invoke(instance)
                                        Log.d(TAG, "Found and called method: ${method.name}")
                                    } catch (e: Exception) {
                                        // Ignore method invocation errors
                                    }
                                }
                            }
                            
                            // Try to set the instance to null
                            try {
                                if (java.lang.reflect.Modifier.isStatic(field.modifiers) && !java.lang.reflect.Modifier.isFinal(field.modifiers)) {
                                    field.set(null, null)
                                    Log.d(TAG, "Set field ${field.name} to null")
                                }
                            } catch (e: Exception) {
                                // Ignore field set errors
                            }
                        }
                    } catch (e: Exception) {
                        // Ignore field access errors
                    }
                }
                
                // Force stop any AudioRecord instances
                try {
                    val audioRecordClass = Class.forName("android.media.AudioRecord")
                    val stopMethod = audioRecordClass.getMethod("stop")
                    val releaseMethod = audioRecordClass.getMethod("release")
                    
                    // Try to access the singleton instance if it exists
                    val fields = audioRecordClass.declaredFields
                    for (field in fields) {
                        field.isAccessible = true
                        try {
                            val obj = field.get(null)
                            if (obj != null && audioRecordClass.isInstance(obj)) {
                                stopMethod.invoke(obj)
                                releaseMethod.invoke(obj)
                                Log.d(TAG, "Stopped AudioRecord instance")
                            }
                        } catch (e: Exception) {
                            // Ignore
                        }
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error stopping AudioRecord: ${e.message}")
                }
                
                Log.d(TAG, "Attempted to stop all voice processing")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to stop voice processor: ${e.message}")
            }
        }
    }
}
