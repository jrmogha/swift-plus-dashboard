package com.maher.swiftplus.core.designsystem.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider

private val DarkColorScheme = darkColorScheme(
    background = SwiftPlusBackground,
    surface = SwiftPlusSurface,
    primary = SwiftPlusGold,
    onPrimary = SwiftPlusBackground,
    secondary = SwiftPlusGoldMuted,
    onSecondary = SwiftPlusTextPrimary,
    error = SwiftPlusError,
    onBackground = SwiftPlusTextPrimary,
    onSurface = SwiftPlusTextPrimary,
    surfaceVariant = SwiftPlusSurfaceGlass
)

@Composable
fun SwiftPlusTheme(
    content: @Composable () -> Unit
) {
    CompositionLocalProvider(LocalSwiftPlusSpacing provides SwiftPlusSpacing()) {
        MaterialTheme(
            colorScheme = DarkColorScheme,
            typography = SwiftPlusTypography,
            shapes = SwiftPlusShapes,
            content = content
        )
    }
}

object SwiftPlusThemeExt {
    val spacing: SwiftPlusSpacing
        @Composable
        get() = LocalSwiftPlusSpacing.current
}
