package com.maher.swiftplus.core.designsystem.theme

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

data class SwiftPlusSpacing(
    val extraSmall: Dp = 4.dp,
    val small: Dp = 8.dp,
    val compact: Dp = 16.dp, // phone standard
    val medium: Dp = 24.dp,  // tablet standard
    val large: Dp = 32.dp,
    val expanded: Dp = 48.dp, // tv standard
    val extraLarge: Dp = 64.dp
)

val LocalSwiftPlusSpacing = androidx.compose.runtime.staticCompositionLocalOf { SwiftPlusSpacing() }
