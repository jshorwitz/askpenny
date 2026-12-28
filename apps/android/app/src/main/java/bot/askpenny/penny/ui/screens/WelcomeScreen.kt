package bot.askpenny.penny.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import bot.askpenny.penny.ui.components.PennyEmblemBadge
import bot.askpenny.penny.ui.theme.PennyColors

@Composable
fun WelcomeScreen(
    onEnterDemo: () -> Unit,
    onConnectSimplifi: () -> Unit,
    onOpenBuildBudget: () -> Unit,
    onOpenVault: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas)
            .padding(horizontal = 24.dp, vertical = 18.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.End
        ) {
            TextButton(onClick = onEnterDemo) {
                Text(
                    text = "Demo",
                    color = PennyColors.Spruce,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 15.sp
                )
            }
        }

        Spacer(modifier = Modifier.weight(1f))

        PennyEmblemBadge(size = 80.dp, cornerRadius = 24.dp)
        Spacer(modifier = Modifier.height(20.dp))

        Text(
            text = "Your family CFO.",
            fontSize = 32.sp,
            fontWeight = FontWeight.Bold,
            color = PennyColors.Ink,
            letterSpacing = (-0.8).sp
        )
        Spacer(modifier = Modifier.height(10.dp))
        Text(
            text = "Don't wrestle with budget sliders or spreadsheets.\nLet Penny AI manage bills, utilities, and family spending privately on your phone.",
            fontSize = 15.sp,
            lineHeight = 22.sp,
            textAlign = TextAlign.Center,
            color = PennyColors.InkSecondary
        )

        Spacer(modifier = Modifier.weight(1f))

        Button(
            onClick = onConnectSimplifi,
            modifier = Modifier
                .fillMaxWidth()
                .height(54.dp),
            shape = RoundedCornerShape(16.dp),
            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
        ) {
            Text(
                text = "Connect Quicken Simplifi",
                fontWeight = FontWeight.SemiBold,
                fontSize = 16.sp,
                color = Color.White
            )
            Spacer(modifier = Modifier.width(8.dp))
            Icon(
                imageVector = Icons.AutoMirrored.Rounded.ArrowForward,
                contentDescription = null,
                tint = Color.White,
                modifier = Modifier.size(18.dp)
            )
        }

        Spacer(modifier = Modifier.height(12.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Surface(
                onClick = onOpenBuildBudget,
                modifier = Modifier.weight(1f).height(48.dp),
                shape = RoundedCornerShape(14.dp),
                color = PennyColors.SpruceTint,
                border = BorderStroke(1.dp, PennyColors.SpruceBorder)
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Text(
                        text = "Let Penny Build It",
                        color = PennyColors.SpruceDeep,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 13.5.sp
                    )
                }
            }

            Surface(
                onClick = onOpenVault,
                modifier = Modifier.weight(1f).height(48.dp),
                shape = RoundedCornerShape(14.dp),
                color = PennyColors.Surface,
                border = BorderStroke(1.dp, PennyColors.Hairline)
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Text(
                        text = "Other Apps & Vault",
                        color = PennyColors.Ink,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 13.5.sp
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(16.dp))

        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center
        ) {
            Icon(
                imageVector = Icons.Rounded.Lock,
                contentDescription = null,
                tint = PennyColors.InkMuted,
                modifier = Modifier.size(13.dp)
            )
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = "AES-256-GCM Private Vault · Zero email inbox required",
                fontSize = 12.sp,
                color = PennyColors.InkMuted
            )
        }
        Spacer(modifier = Modifier.height(10.dp))
    }
}
