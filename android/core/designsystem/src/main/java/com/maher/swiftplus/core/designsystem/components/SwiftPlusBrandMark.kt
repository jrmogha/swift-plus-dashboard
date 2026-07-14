package com.maher.swiftplus.core.designsystem.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldGradientStart
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldGradientEnd
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldBright

@Composable
fun SwiftPlusBrandMark(
    modifier: Modifier = Modifier,
    size: Dp = 48.dp,
    showWordmark: Boolean = true
) {
    Row(
        modifier = modifier,
        verticalAlignment = Alignment.CenterVertically
    ) {
        // Logo Graphic
        Canvas(modifier = Modifier.size(size)) {
            val strokeWidth = size.toPx() * 0.12f
            val goldBrush = Brush.linearGradient(
                colors = listOf(SwiftPlusGoldBright, SwiftPlusGoldGradientEnd),
                start = Offset(0f, 0f),
                end = Offset(size.toPx(), size.toPx())
            )

            // Draw a stylized 'S' that evokes a play icon feeling (dynamic curves)
            val path = Path().apply {
                val pad = size.toPx() * 0.2f
                val w = size.toPx() - pad * 2
                val h = size.toPx() - pad * 2
                
                // Top arc of S
                moveTo(pad + w, pad + h * 0.25f)
                cubicTo(
                    pad + w, pad,
                    pad, pad,
                    pad, pad + h * 0.25f
                )
                // Diagonal stroke down
                cubicTo(
                    pad, pad + h * 0.5f,
                    pad + w, pad + h * 0.5f,
                    pad + w, pad + h * 0.75f
                )
                // Bottom arc of S
                cubicTo(
                    pad + w, pad + h,
                    pad, pad + h,
                    pad, pad + h * 0.75f
                )
            }

            drawPath(
                path = path,
                brush = goldBrush,
                style = Stroke(
                    width = strokeWidth,
                    cap = StrokeCap.Round,
                    join = StrokeJoin.Round
                )
            )

            // Draw a small subtle plus
            val plusSize = size.toPx() * 0.25f
            val plusX = size.toPx() * 0.8f
            val plusY = size.toPx() * 0.2f
            
            drawLine(
                brush = goldBrush,
                start = Offset(plusX, plusY - plusSize / 2),
                end = Offset(plusX, plusY + plusSize / 2),
                strokeWidth = strokeWidth * 0.6f,
                cap = StrokeCap.Round
            )
            drawLine(
                brush = goldBrush,
                start = Offset(plusX - plusSize / 2, plusY),
                end = Offset(plusX + plusSize / 2, plusY),
                strokeWidth = strokeWidth * 0.6f,
                cap = StrokeCap.Round
            )
        }

        if (showWordmark) {
            Spacer(modifier = Modifier.width(size / 4))
            Text(
                text = "SWIFT+",
                color = SwiftPlusTextPrimary,
                fontWeight = FontWeight.Bold,
                fontSize = (size.value * 0.45f).sp,
                letterSpacing = 2.sp
            )
        }
    }
}
