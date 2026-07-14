package com.maher.swiftplus.core.designsystem.icon

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.unit.dp
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGold

@Composable
fun SwiftPlusBrandLogo(modifier: Modifier = Modifier) {
    // Temporary Vector implementation of "S + Play symbol + Plus"
    Canvas(modifier = modifier.size(64.dp)) {
        val path = Path().apply {
            moveTo(size.width * 0.2f, size.height * 0.2f)
            lineTo(size.width * 0.8f, size.height * 0.5f)
            lineTo(size.width * 0.2f, size.height * 0.8f)
            close()
        }
        drawPath(
            path = path,
            color = SwiftPlusGold,
            style = Fill
        )
        
        // Plus Mark
        drawRect(
            color = SwiftPlusGold,
            topLeft = androidx.compose.ui.geometry.Offset(size.width * 0.85f, size.height * 0.15f),
            size = androidx.compose.ui.geometry.Size(size.width * 0.15f, size.height * 0.05f)
        )
        drawRect(
            color = SwiftPlusGold,
            topLeft = androidx.compose.ui.geometry.Offset(size.width * 0.9f, size.height * 0.1f),
            size = androidx.compose.ui.geometry.Size(size.width * 0.05f, size.height * 0.15f)
        )
    }
}
