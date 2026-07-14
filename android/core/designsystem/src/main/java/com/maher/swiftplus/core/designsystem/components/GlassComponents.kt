package com.maher.swiftplus.core.designsystem.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp
import com.maher.swiftplus.core.designsystem.theme.*

@Composable
fun SwiftPlusGlassSurface(
    modifier: Modifier = Modifier,
    shape: Shape = SwiftPlusShapes.large,
    content: @Composable BoxScope.() -> Unit
) {
    Box(
        modifier = modifier
            .background(
                brush = Brush.verticalGradient(
                    colors = listOf(
                        SwiftPlusSurfaceGlass,
                        Color.Transparent
                    )
                ),
                shape = shape
            )
            .border(
                width = 1.dp,
                color = SwiftPlusBorder.copy(alpha = 0.5f),
                shape = shape
            ),
        content = content
    )
}

@Composable
fun SwiftPlusGoldButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    isFocused: Boolean = false
) {
    Surface(
        modifier = modifier
            .clickable(onClick = onClick)
            .border(
                width = if (isFocused) 3.dp else 1.dp,
                color = if (isFocused) SwiftPlusFocusBorder else SwiftPlusGold,
                shape = PillShape
            ),
        shape = PillShape,
        color = SwiftPlusGoldMuted.copy(alpha = if (isFocused) 0.8f else 0.5f)
    ) {
        Box(contentAlignment = Alignment.Center, modifier = Modifier.padding(horizontal = 24.dp, vertical = 12.dp)) {
            Text(
                text = text,
                style = SwiftPlusTypography.labelLarge,
                color = SwiftPlusTextPrimary
            )
        }
    }
}

@Composable
fun SwiftPlusFocusContainer(
    modifier: Modifier = Modifier,
    onClick: () -> Unit = {},
    content: @Composable BoxScope.(isFocused: Boolean) -> Unit
) {
    var isFocused by remember { mutableStateOf(false) }
    Box(
        modifier = modifier
            .onFocusChanged { isFocused = it.isFocused }
            .focusable()
            .clickable { onClick() }
            .border(
                width = if (isFocused) 3.dp else 1.dp,
                color = if (isFocused) SwiftPlusFocusBorder else SwiftPlusBorder,
                shape = SwiftPlusShapes.large
            )
            .background(
                color = if (isFocused) SwiftPlusGoldMuted.copy(alpha = 0.2f) else SwiftPlusSurfaceGlass,
                shape = SwiftPlusShapes.large
            )
            .padding(16.dp),
        content = { content(isFocused) }
    )
}
