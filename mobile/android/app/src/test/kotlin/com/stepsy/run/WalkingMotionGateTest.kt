package com.stepsy.run

import org.junit.Assert.assertEquals
import org.junit.Test

class WalkingMotionGateTest {
    @Test fun countsConfirmedWalkingOnceAndResumesAfterIdle() {
        val gate = WalkingMotionGate()
        val first = walk(gate, 1000)
        val afterIdle = walk(gate, 181_000)
        assertEquals(8, first)
        assertEquals(8, afterIdle)
    }

    @Test fun rejectsSideToSideShakeAndIsolatedBump() {
        val gate = WalkingMotionGate()
        var steps = 0
        val peaks = listOf(1500L, 2100L, 2700L, 3300L, 4700L)
        for (at in 1000L..5000L step 20) {
            val peak = peaks.any { at in it..it + 100 }
            steps += gate.sample(
                at, if (peak && at < 4700) 8f else 0f,
                0f, if (peak) 11.3f else 9.8f,
            )
            if (at in peaks) steps += gate.detector(at)
        }
        assertEquals(0, steps)
    }

    @Test fun acceptsDelayedCounterBatchButNeverReusesFootfalls() {
        val gate = WalkingMotionGate()
        walk(gate, 1000, detector = false)
        assertEquals(8, gate.counter(6200, 8))
        assertEquals(0, gate.counter(6500, 8))
        gate.reset()
        assertEquals(0, gate.counter(7000, 8))
    }

    @Test fun fastVerticalShakingDoesNotEstablishWalkingCadence() {
        val gate = WalkingMotionGate()
        val peaks = (0..11).map { 1400L + it * 220 }
        var steps = 0
        for (at in 1000L..4400L step 20) {
            val peak = peaks.any { at in it..it + 60 }
            steps += gate.sample(at, 0f, 0f, if (peak) 12f else 9.8f)
            if (at in peaks) steps += gate.detector(at)
        }
        assertEquals(0, steps)
    }

    @Test fun unmatchedDetectorPulseDoesNotHoldUpNextWalk() {
        val gate = WalkingMotionGate()
        assertEquals(0, gate.detector(900))
        assertEquals(8, walk(gate, 1000))
    }

    private fun walk(gate: WalkingMotionGate, start: Long, detector: Boolean = true): Int {
        val peaks = (0..7).map { start + 400 + it * 600 }
        var steps = 0
        for (at in start..start + 4900 step 20) {
            val peak = peaks.any { at in it..it + 100 }
            steps += gate.sample(at, 0.3f, 0.2f, if (peak) 12f else 9.8f)
            if (detector && at in peaks) steps += gate.detector(at)
        }
        return steps
    }
}
