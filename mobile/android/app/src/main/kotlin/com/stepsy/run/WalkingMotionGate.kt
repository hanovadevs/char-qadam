package com.stepsy.run

import kotlin.math.sqrt

/**
 * Corroborates hardware steps with sustained, mostly vertical footfall impulses.
 * Acceleration alone never adds steps. Sensor timestamps let a delayed counter
 * batch use recent motion evidence, including while the display is off.
 */
internal class WalkingMotionGate {
    private data class CounterBatch(val at: Long, var remaining: Int, val from: Long)

    private val confirmed = ArrayDeque<Long>()
    private val starting = ArrayDeque<Long>()
    private val batches = ArrayDeque<CounterBatch>()
    private var lastPeak: Long? = null
    private var walking = false
    private var gravityX = 0.0
    private var gravityY = 0.0
    private var gravityZ = 0.0
    private var lastSample: Long? = null
    private var armed = true

    fun reset() {
        confirmed.clear()
        starting.clear()
        batches.clear()
        lastPeak = null
        walking = false
        lastSample = null
        armed = true
    }

    fun sample(at: Long, x: Float, y: Float, z: Float): Int {
        val previous = lastSample
        if (previous != null && at <= previous) return 0
        lastSample = at
        if (previous == null || at - previous > 250) {
            gravityX = x.toDouble()
            gravityY = y.toDouble()
            gravityZ = z.toDouble()
            armed = true
            return match(at)
        }

        val alpha = (at - previous) / (650.0 + at - previous)
        gravityX += alpha * (x - gravityX)
        gravityY += alpha * (y - gravityY)
        gravityZ += alpha * (z - gravityZ)
        val gravity = sqrt(gravityX * gravityX + gravityY * gravityY + gravityZ * gravityZ)
        if (gravity < 5 || gravity > 14) return match(at)
        val dx = x - gravityX
        val dy = y - gravityY
        val dz = z - gravityZ
        val vertical = (dx * gravityX + dy * gravityY + dz * gravityZ) / gravity
        val sidewaysSquared = dx * dx + dy * dy + dz * dz - vertical * vertical
        if (vertical < 0.25) armed = true
        if (armed && vertical > 0.95) {
            armed = false
            if (vertical < 12 && sidewaysSquared < (vertical * 1.6 + 1.2).let { it * it }) {
                footfall(at)
            } else {
                starting.clear()
                lastPeak = null
                walking = false
            }
        }
        return match(at)
    }

    private fun footfall(at: Long) {
        val interval = lastPeak?.let { at - it }
        lastPeak = at
        if (interval == null || interval !in 300..1350) {
            starting.clear()
            walking = false
        }
        if (walking) {
            confirmed.addLast(at)
            return
        }
        starting.addLast(at)
        if (starting.size == 3) {
            confirmed.addAll(starting)
            starting.clear()
            walking = true
        }
    }

    fun detector(at: Long): Int {
        batches.addLast(CounterBatch(at, 1, at - 350))
        return match(maxOf(at, lastSample ?: at))
    }

    fun counter(at: Long, delta: Int): Int {
        if (delta > 0) {
            val window = (delta.toLong() * 1350 + 500).coerceIn(1600, MAX_BATCH_AGE)
            batches.addLast(CounterBatch(at, delta, at - window))
        }
        return match(maxOf(at, lastSample ?: at))
    }

    private fun match(now: Long): Int {
        while (confirmed.firstOrNull()?.let { now - it > MAX_BATCH_AGE } == true) {
            confirmed.removeFirst()
        }
        var steps = 0
        while (batches.isNotEmpty()) {
            val batch = batches.first()
            while (confirmed.firstOrNull()?.let { it < batch.from } == true) {
                confirmed.removeFirst()
            }
            while (batch.remaining > 0 && confirmed.firstOrNull()?.let { it <= batch.at + 240 } == true) {
                confirmed.removeFirst()
                batch.remaining--
                steps++
            }
            val nextFootfall = confirmed.firstOrNull()
            if (batch.remaining == 0 || now - batch.at > 3000 ||
                (nextFootfall != null && nextFootfall > batch.at + 240)) {
                batches.removeFirst()
            } else {
                break
            }
        }
        return steps
    }

    private companion object {
        const val MAX_BATCH_AGE = 15_000L
    }
}
