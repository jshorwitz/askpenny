package bot.askpenny.penny.ui.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import bot.askpenny.penny.ui.theme.PennyColors

/**
 * Bespoke woven coin-orbit "P" emblem for Penny AI.
 */
@Composable
fun PennyEmblemBadge(
    size: Dp = 56.dp,
    cornerRadius: Dp = 16.dp,
    modifier: Modifier = Modifier
) {
    Box(
        modifier = modifier
            .size(size)
            .clip(RoundedCornerShape(cornerRadius))
            .background(
                Brush.linearGradient(
                    colors = listOf(PennyColors.Spruce, PennyColors.SpruceDeep)
                )
            ),
        contentAlignment = Alignment.Center
    ) {
        Canvas(modifier = Modifier.size(size * 0.72f)) {
            val w = this.size.width
            val h = this.size.height
            val stroke = w * 0.095f

            // Outer coin-orbit ring
            drawArc(
                color = Color(0xFFE6F4EE),
                startAngle = -50f,
                sweepAngle = 310f,
                useCenter = false,
                topLeft = Offset(w * 0.08f, h * 0.08f),
                size = Size(w * 0.84f, h * 0.84f),
                style = Stroke(width = stroke * 0.65f, cap = StrokeCap.Round)
            )

            // Vertical stem of P
            val stemX = w * 0.36f
            drawLine(
                color = Color.White,
                start = Offset(stemX, h * 0.76f),
                end = Offset(stemX, h * 0.24f),
                strokeWidth = stroke * 1.15f,
                cap = StrokeCap.Round
            )

            // Bowl of P
            drawArc(
                color = Color.White,
                startAngle = -90f,
                sweepAngle = 180f,
                useCenter = false,
                topLeft = Offset(stemX - w * 0.12f, h * 0.24f),
                size = Size(w * 0.48f, h * 0.30f),
                style = Stroke(width = stroke * 1.15f, cap = StrokeCap.Round, join = StrokeJoin.Round)
            )

            // Top & middle horizontal strokes of P bowl
            drawLine(
                color = Color.White,
                start = Offset(stemX, h * 0.24f),
                end = Offset(stemX + w * 0.14f, h * 0.24f),
                strokeWidth = stroke * 1.15f,
                cap = StrokeCap.Round
            )
            drawLine(
                color = Color.White,
                start = Offset(stemX, h * 0.54f),
                end = Offset(stemX + w * 0.14f, h * 0.54f),
                strokeWidth = stroke * 1.15f,
                cap = StrokeCap.Round
            )

            // Accent mint coin dot
            drawCircle(
                color = Color(0xFF8EE0BE),
                radius = w * 0.075f,
                center = Offset(w * 0.73f, h * 0.72f)
            )
        }
    }
}
