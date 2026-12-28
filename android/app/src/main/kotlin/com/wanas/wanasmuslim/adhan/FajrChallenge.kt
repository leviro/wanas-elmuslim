package com.wanas.wanasmuslim.adhan

import kotlin.random.Random

/**
 * Sums the Fajr alarm asks before it stops, so that it is not stopped half
 * asleep. Two-digit addition and subtraction, four answers to pick from.
 */
data class Question(val text: String, val answer: Int, val choices: List<Int>) {
    companion object {
        fun next(random: Random = Random.Default): Question {
            val a = random.nextInt(23, 90)
            val b = random.nextInt(12, a - 5)
            val add = random.nextBoolean()
            val answer = if (add) a + b else a - b
            // Wrong answers close to the right one, so it must be worked out.
            val wrong = listOf(-10, -2, -1, 1, 2, 10)
                .map { answer + it }
                .filter { it >= 0 }
                .shuffled(random)
                .take(3)
            val text = "${arabic(a)} ${if (add) "+" else "−"} ${arabic(b)}"
            return Question(text, answer, (wrong + answer).shuffled(random))
        }

        fun arabic(n: Int): String =
            n.toString().map { if (it.isDigit()) '٠' + (it - '0') else it }.joinToString("")
    }
}
