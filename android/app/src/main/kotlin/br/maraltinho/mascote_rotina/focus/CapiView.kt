package br.maraltinho.mascote_rotina.focus

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.util.AttributeSet
import android.view.View
import kotlin.math.min

/** Capi simplificado, desenhado em vetor para a tela de bloqueio. */
class CapiView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
) : View(context, attrs) {

    private val fur = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFE3BE8F.toInt()
    }
    private val muzzle = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFF3DDBE.toInt()
    }
    private val outline = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF4A342A.toInt()
        style = Paint.Style.STROKE
        strokeWidth = 3f
        strokeCap = Paint.Cap.ROUND
    }
    private val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF4A342A.toInt()
    }
    private val scarf = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF2F6F6A.toInt()
    }
    private val shine = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFFFFFFF.toInt()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val scale = min(width, height) / 100f
        canvas.save()
        canvas.translate((width - 100f * scale) / 2f, (height - 100f * scale) / 2f)
        canvas.scale(scale, scale)

        // Orelhas atrás da cabeça.
        canvas.drawCircle(26f, 26f, 11f, fur)
        canvas.drawCircle(74f, 26f, 11f, fur)
        canvas.drawCircle(26f, 26f, 11f, outline)
        canvas.drawCircle(74f, 26f, 11f, outline)

        val head = RectF(10f, 20f, 90f, 88f)
        canvas.drawRoundRect(head, 36f, 36f, fur)
        canvas.drawRoundRect(head, 36f, 36f, outline)

        val snout = RectF(28f, 54f, 72f, 84f)
        canvas.drawRoundRect(snout, 18f, 18f, muzzle)
        canvas.drawRoundRect(snout, 18f, 18f, outline)

        canvas.drawCircle(45f, 68f, 2.2f, ink)
        canvas.drawCircle(55f, 68f, 2.2f, ink)
        canvas.drawLine(50f, 70f, 50f, 76f, outline)

        canvas.drawCircle(37f, 46f, 4.2f, ink)
        canvas.drawCircle(63f, 46f, 4.2f, ink)
        canvas.drawCircle(38.6f, 44.4f, 1.3f, shine)
        canvas.drawCircle(64.6f, 44.4f, 1.3f, shine)

        val band = RectF(18f, 82f, 82f, 94f)
        canvas.drawRoundRect(band, 7f, 7f, scarf)

        canvas.restore()
    }
}
