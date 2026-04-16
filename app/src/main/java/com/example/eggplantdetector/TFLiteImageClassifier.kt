package com.example.eggplantdetector

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import org.tensorflow.lite.DataType
import org.tensorflow.lite.Interpreter
import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.channels.FileChannel

class TFLiteImageClassifier(context: Context) : Closeable {

    data class Prediction(val label: String, val confidence: Float)
    data class ClassificationResult(
        val label: String,
        val confidence: Float,
        val topResults: List<Prediction>
    )

    private val interpreter: Interpreter
    private val labels: List<String>
    private val inputHeight: Int
    private val inputWidth: Int
    private val inputChannels: Int
    private val inputType: DataType
    private val outputType: DataType

    init {
        interpreter = Interpreter(
            loadModelFile(context, "model.tflite"),
            Interpreter.Options().apply { setNumThreads(4) }
        )
        labels = context.assets.open("labels.txt")
            .bufferedReader()
            .readLines()
            .filter { it.isNotBlank() }

        val inputShape = interpreter.getInputTensor(0).shape()
        inputHeight = inputShape[1]
        inputWidth = inputShape[2]
        inputChannels = inputShape[3]
        inputType = interpreter.getInputTensor(0).dataType()
        outputType = interpreter.getOutputTensor(0).dataType()
    }

    fun classify(bitmap: Bitmap, rotationDegrees: Int): ClassificationResult? {
        val rotatedBitmap = bitmap.rotate(rotationDegrees)
        val scaledBitmap = Bitmap.createScaledBitmap(rotatedBitmap, inputWidth, inputHeight, true)
        val inputBuffer = bitmapToBuffer(scaledBitmap)

        val output = when (outputType) {
            DataType.FLOAT32 -> Array(1) { FloatArray(labels.size) }
            DataType.UINT8 -> Array(1) { ByteArray(labels.size) }
            else -> return null
        }

        interpreter.run(inputBuffer, output)

        val predictions = when (output) {
            is Array<*> -> {
                when (val first = output.firstOrNull()) {
                    is FloatArray -> first.mapIndexed { index, score ->
                        Prediction(labels.getOrElse(index) { "class_$index" }, score)
                    }

                    is ByteArray -> first.mapIndexed { index, score ->
                        Prediction(
                            labels.getOrElse(index) { "class_$index" },
                            (score.toInt() and 0xFF) / 255f
                        )
                    }

                    else -> emptyList()
                }
            }

            else -> emptyList()
        }

        val topResults = predictions
            .sortedByDescending { it.confidence }
            .take(3)

        return topResults.firstOrNull()?.let { best ->
            ClassificationResult(
                label = best.label,
                confidence = best.confidence,
                topResults = topResults
            )
        }
    }

    private fun bitmapToBuffer(bitmap: Bitmap): ByteBuffer {
        val bytesPerChannel = if (inputType == DataType.FLOAT32) 4 else 1
        val inputBuffer = ByteBuffer.allocateDirect(
            inputWidth * inputHeight * inputChannels * bytesPerChannel
        ).order(ByteOrder.nativeOrder())

        val intValues = IntArray(inputWidth * inputHeight)
        bitmap.getPixels(intValues, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)

        for (pixel in intValues) {
            val red = (pixel shr 16 and 0xFF)
            val green = (pixel shr 8 and 0xFF)
            val blue = (pixel and 0xFF)

            if (inputType == DataType.FLOAT32) {
                inputBuffer.putFloat(red / 255f)
                inputBuffer.putFloat(green / 255f)
                inputBuffer.putFloat(blue / 255f)
            } else {
                inputBuffer.put(red.toByte())
                inputBuffer.put(green.toByte())
                inputBuffer.put(blue.toByte())
            }
        }

        inputBuffer.rewind()
        return inputBuffer
    }

    private fun Bitmap.rotate(rotationDegrees: Int): Bitmap {
        if (rotationDegrees == 0) return this
        val matrix = Matrix().apply { postRotate(rotationDegrees.toFloat()) }
        return Bitmap.createBitmap(this, 0, 0, width, height, matrix, true)
    }

    override fun close() {
        interpreter.close()
    }

    private fun loadModelFile(context: Context, assetName: String): ByteBuffer {
        val fileDescriptor = context.assets.openFd(assetName)
        FileInputStream(fileDescriptor.fileDescriptor).channel.use { fileChannel ->
            return fileChannel.map(
                FileChannel.MapMode.READ_ONLY,
                fileDescriptor.startOffset,
                fileDescriptor.declaredLength
            )
        }
    }
}
