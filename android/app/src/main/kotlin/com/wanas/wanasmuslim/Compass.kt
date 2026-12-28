package com.wanas.wanasmuslim

import android.app.Activity
import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel

/** The phone's heading from true north, for the qibla screen. */
class Compass(private val activity: Activity) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var declination = 0f

    /** [arguments] holds the place, which decides where magnetic north is. */
    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val place = arguments as Map<*, *>
        declination = GeomagneticField(
            (place["latitude"] as Double).toFloat(),
            (place["longitude"] as Double).toFloat(),
            0f,
            System.currentTimeMillis(),
        ).declination
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            ?: sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        if (sensor == null) {
            events.error("no_sensor", null, null)
            return
        }
        sink = events
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sensors.unregisterListener(this)
        sink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        // Some phones send more values than the matrix call accepts.
        val vector = if (event.values.size > 4) event.values.copyOf(4) else event.values
        val matrix = FloatArray(9)
        SensorManager.getRotationMatrixFromVector(matrix, vector)

        @Suppress("DEPRECATION")
        val rotation = activity.windowManager.defaultDisplay.rotation
        val (x, y) = when (rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        val screen = FloatArray(9)
        SensorManager.remapCoordinateSystem(matrix, x, y, screen)
        val angles = FloatArray(3)
        SensorManager.getOrientation(screen, angles)

        val heading = (Math.toDegrees(angles[0].toDouble()) + declination + 360) % 360
        sink?.success(
            mapOf(
                "heading" to heading,
                "poor" to (event.accuracy <= SensorManager.SENSOR_STATUS_ACCURACY_LOW),
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
}
