package com.maher.swiftplus.core.designsystem.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusBackground
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusBackgroundElevated
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusBorder
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusError
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusFocusBorder
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGold
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldBright
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldGradientEnd
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusGoldGradientStart
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusShapes
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusSurface
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusSurfaceGlass
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextMuted
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextSecondary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTypography

@Composable
fun SwiftPlusScreenBackground(
    modifier: Modifier = Modifier,
    content: @Composable BoxScope.() -> Unit
) {
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(
                Brush.radialGradient(
                    colors = listOf(
                        SwiftPlusBackgroundElevated,
                        SwiftPlusBackground
                    ),
                    radius = 2000f
                )
            ),
        content = content
    )
}

@Composable
fun SwiftPlusGlassPanel(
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
                color = SwiftPlusBorder.copy(alpha = 0.3f),
                shape = shape
            ),
        content = content
    )
}

@Composable
fun SwiftPlusPrimaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isFocused by interactionSource.collectIsFocusedAsState()
    val isPressed by interactionSource.collectIsPressedAsState()

    val scale by animateFloatAsState(
        targetValue = if (isPressed) 0.97f else if (isFocused) 1.05f else 1f,
        animationSpec = tween(150), label = "buttonScale"
    )

    Surface(
        onClick = onClick,
        modifier = modifier
            .scale(scale)
            .border(
                width = if (isFocused) 3.dp else 1.dp,
                color = if (isFocused) SwiftPlusTextPrimary else Color.Transparent,
                shape = RoundedCornerShape(50)
            ),
        shape = RoundedCornerShape(50),
        enabled = enabled,
        interactionSource = interactionSource,
        color = Color.Transparent
    ) {
        Box(
            modifier = Modifier
                .background(
                    if (enabled) Brush.horizontalGradient(listOf(SwiftPlusGoldGradientStart, SwiftPlusGoldGradientEnd))
                    else SolidColor(SwiftPlusSurface)
                )
                .padding(horizontal = 32.dp, vertical = 16.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = text,
                style = SwiftPlusTypography.labelLarge,
                color = if (enabled) SwiftPlusBackground else SwiftPlusTextMuted,
                fontWeight = FontWeight.Bold
            )
        }
    }
}

@Composable
fun SwiftPlusSecondaryAction(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isFocused by interactionSource.collectIsFocusedAsState()

    Surface(
        onClick = onClick,
        modifier = modifier,
        color = Color.Transparent,
        interactionSource = interactionSource
    ) {
        Text(
            text = text,
            style = SwiftPlusTypography.labelLarge,
            color = if (isFocused) SwiftPlusGoldBright else SwiftPlusTextSecondary,
            modifier = Modifier.padding(8.dp)
        )
    }
}

@Composable
fun SwiftPlusLanguageOption(
    title: String,
    subtitle: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isFocused by interactionSource.collectIsFocusedAsState()
    
    val scale by animateFloatAsState(
        targetValue = if (isFocused) 1.02f else 1f,
        animationSpec = tween(150), label = "langScale"
    )

    Surface(
        onClick = onClick,
        modifier = modifier
            .fillMaxWidth()
            .scale(scale)
            .border(
                width = if (isFocused) 2.dp else 1.dp,
                color = if (isFocused) SwiftPlusGoldBright else SwiftPlusBorder,
                shape = SwiftPlusShapes.large
            ),
        shape = SwiftPlusShapes.large,
        color = if (isFocused) SwiftPlusSurface else SwiftPlusSurfaceGlass,
        interactionSource = interactionSource
    ) {
        Row(
            modifier = Modifier.padding(24.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    style = SwiftPlusTypography.titleLarge,
                    color = if (isFocused) SwiftPlusGoldBright else SwiftPlusTextPrimary
                )
                Text(
                    text = subtitle,
                    style = SwiftPlusTypography.bodyMedium,
                    color = SwiftPlusTextSecondary
                )
            }
        }
    }
}

@Composable
fun SwiftPlusTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
    placeholder: String = "",
    isError: Boolean = false,
    visualTransformation: androidx.compose.ui.text.input.VisualTransformation = androidx.compose.ui.text.input.VisualTransformation.None,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    trailingIcon: (@Composable () -> Unit)? = null
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isFocused by interactionSource.collectIsFocusedAsState()

    val borderColor = when {
        isError -> SwiftPlusError
        isFocused -> SwiftPlusFocusBorder
        else -> SwiftPlusBorder
    }

    Column(modifier = modifier) {
        Text(
            text = label,
            style = SwiftPlusTypography.bodyMedium,
            color = if (isFocused) SwiftPlusGoldBright else SwiftPlusTextSecondary,
            modifier = Modifier.padding(bottom = 8.dp)
        )
        BasicTextField(
            value = value,
            onValueChange = onValueChange,
            modifier = Modifier
                .fillMaxWidth()
                .background(SwiftPlusSurfaceGlass, SwiftPlusShapes.medium)
                .border(1.dp, borderColor, SwiftPlusShapes.medium)
                .padding(16.dp),
            textStyle = SwiftPlusTypography.bodyLarge.copy(color = SwiftPlusTextPrimary),
            keyboardOptions = keyboardOptions,
            keyboardActions = keyboardActions,
            visualTransformation = visualTransformation,
            interactionSource = interactionSource,
            cursorBrush = SolidColor(SwiftPlusGoldBright),
            decorationBox = { innerTextField ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(modifier = Modifier.weight(1f)) {
                        if (value.isEmpty()) {
                            Text(text = placeholder, style = SwiftPlusTypography.bodyLarge, color = SwiftPlusTextMuted)
                        }
                        innerTextField()
                    }
                    if (trailingIcon != null) {
                        Spacer(modifier = Modifier.width(8.dp))
                        trailingIcon()
                    }
                }
            }
        )
    }
}

@Composable
fun SwiftPlusErrorBanner(
    message: String,
    modifier: Modifier = Modifier
) {
    AnimatedVisibility(
        visible = message.isNotEmpty(),
        enter = fadeIn(),
        exit = fadeOut(),
        modifier = modifier
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(SwiftPlusError.copy(alpha = 0.2f), SwiftPlusShapes.medium)
                .border(1.dp, SwiftPlusError, SwiftPlusShapes.medium)
                .padding(16.dp)
        ) {
            Text(
                text = message,
                style = SwiftPlusTypography.bodyMedium,
                color = SwiftPlusError
            )
        }
    }
}

@Composable
fun SwiftPlusLoadingOverlay(
    isLoading: Boolean,
    modifier: Modifier = Modifier
) {
    AnimatedVisibility(
        visible = isLoading,
        enter = fadeIn(),
        exit = fadeOut(),
        modifier = modifier.fillMaxSize()
    ) {
        Box(
            modifier = Modifier
                .background(SwiftPlusBackground.copy(alpha = 0.8f))
                .clickable(enabled = false) {}
                .focusable(false),
            contentAlignment = Alignment.Center
        ) {
            CircularProgressIndicator(color = SwiftPlusGoldBright)
        }
    }
}
