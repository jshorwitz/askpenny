package bot.askpenny.penny.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import bot.askpenny.penny.model.HouseholdAlert
import bot.askpenny.penny.model.PennyUiState
import bot.askpenny.penny.ui.theme.PennyColors

@Composable
fun AskPennyScreen(
    state: PennyUiState,
    onSendPrompt: (String) -> Unit
) {
    var draft by remember { mutableStateOf("") }
    val chips = listOf(
        "Cut dining by \$100",
        "Check electric & gas bills",
        "Auto-balance my budget",
        "Cancel unused Hulu"
    )

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas)
            .padding(bottom = 86.dp)
    ) {
        Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            Text("Ask Penny AI", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = PennyColors.Ink)
            Text("Tell Penny how to adjust your budget or bills in plain English.", fontSize = 13.sp, color = PennyColors.InkSecondary)
        }

        LazyRow(
            contentPadding = PaddingValues(horizontal = 20.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            items(chips) { chip ->
                Surface(
                    onClick = { onSendPrompt(chip) },
                    shape = RoundedCornerShape(20.dp),
                    color = PennyColors.SpruceTint,
                    border = BorderStroke(1.dp, PennyColors.SpruceBorder)
                ) {
                    Text(
                        text = chip,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = PennyColors.SpruceDeep,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp)
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(10.dp))

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            items(state.messages, key = { it.id }) { msg ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = if (msg.fromPenny) Arrangement.Start else Arrangement.End
                ) {
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = if (msg.fromPenny) PennyColors.Surface else PennyColors.Spruce,
                        border = if (msg.fromPenny) BorderStroke(1.dp, PennyColors.Hairline) else null
                    ) {
                        Text(
                            text = msg.text,
                            fontSize = 14.sp,
                            lineHeight = 20.sp,
                            color = if (msg.fromPenny) PennyColors.Ink else Color.White,
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 11.dp)
                        )
                    }
                }
            }
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(PennyColors.Surface)
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedTextField(
                value = draft,
                onValueChange = { draft = it },
                placeholder = { Text("Ask Penny to adjust your budget...") },
                modifier = Modifier.weight(1f),
                singleLine = true,
                shape = RoundedCornerShape(14.dp)
            )
            Spacer(modifier = Modifier.width(8.dp))
            IconButton(
                onClick = {
                    if (draft.isNotBlank()) {
                        onSendPrompt(draft)
                        draft = ""
                    }
                }
            ) {
                Icon(Icons.AutoMirrored.Rounded.Send, contentDescription = "Send", tint = PennyColors.Spruce)
            }
        }
    }
}

@Composable
fun BuildBudgetSheetContent(
    state: PennyUiState,
    onAskAdjust: (String) -> Unit,
    onApprovePlan: () -> Unit,
    onDismiss: () -> Unit
) {
    var chatInput by remember { mutableStateOf("") }
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("Penny's AI Budget Plan", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = PennyColors.Ink)
            TextButton(onClick = onDismiss) { Text("Close", color = PennyColors.Spruce) }
        }
        Text(
            text = "Built from your trailing spending — no manual sliders. Total plan: \$${state.totalMonthlyBudget}/mo with \$${state.monthlyIncome - state.totalMonthlyBudget}/mo saved.",
            fontSize = 13.5.sp,
            color = PennyColors.InkSecondary
        )
        state.categories.take(4).forEach { cat ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(cat.name, fontSize = 14.sp, color = PennyColors.Ink)
                Text("\$${cat.monthlyLimit}/mo", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = PennyColors.Spruce)
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(
                value = chatInput,
                onValueChange = { chatInput = it },
                placeholder = { Text("e.g., Cut dining by \$100") },
                modifier = Modifier.weight(1f),
                singleLine = true
            )
            Spacer(modifier = Modifier.width(8.dp))
            Button(
                onClick = {
                    if (chatInput.isNotBlank()) {
                        onAskAdjust(chatInput)
                        chatInput = ""
                    }
                },
                colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
            ) {
                Text("Update")
            }
        }
        Button(
            onClick = onApprovePlan,
            modifier = Modifier.fillMaxWidth().height(50.dp),
            shape = RoundedCornerShape(14.dp),
            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
        ) {
            Text("Approve Penny's Plan", fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
        }
        Spacer(modifier = Modifier.height(14.dp))
    }
}

@Composable
fun PrivateVaultSheetContent(
    state: PennyUiState,
    onConnectMonarch: () -> Unit,
    onCreateVault: (String, String) -> Unit,
    onShareRecoveryKey: () -> Unit,
    onShareVaultBackup: () -> Unit,
    onRestoreVaultClick: (String, String) -> Unit,
    onContinue: () -> Unit
) {
    var username by remember { mutableStateOf(state.vaultUsername ?: "") }
    var password by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Text("Connect & Private Family Vault", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = PennyColors.Ink)
        Text(
            text = "Lock your household budget, utility bills, and settings with your own username, password, and downloadable recovery key.",
            fontSize = 13.sp,
            color = PennyColors.InkSecondary
        )
        Surface(
            onClick = onConnectMonarch,
            shape = RoundedCornerShape(14.dp),
            color = PennyColors.SurfaceSubtle
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(14.dp),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("Monarch Money (Mint alternative)", fontWeight = FontWeight.SemiBold, color = PennyColors.Ink)
                Text("Connect ->", color = PennyColors.Spruce, fontWeight = FontWeight.Bold)
            }
        }
        OutlinedTextField(
            value = username,
            onValueChange = { username = it },
            label = { Text("Vault username or email") },
            modifier = Modifier.fillMaxWidth(),
            singleLine = true
        )
        OutlinedTextField(
            value = password,
            onValueChange = { password = it },
            label = { Text("Vault password (6+ characters)") },
            visualTransformation = PasswordVisualTransformation(),
            modifier = Modifier.fillMaxWidth(),
            singleLine = true
        )
        if (state.vaultError != null) {
            Text(state.vaultError, color = PennyColors.Coral, fontSize = 12.5.sp)
        }
        Button(
            onClick = { onCreateVault(username, password) },
            modifier = Modifier.fillMaxWidth().height(48.dp),
            shape = RoundedCornerShape(14.dp),
            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
        ) {
            Text(if (state.vaultRecoveryKey == null) "Create Vault & Generate Key" else "Refresh Vault & Keys")
        }

        if (state.vaultRecoveryKey != null) {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = PennyColors.SpruceTint,
                border = BorderStroke(1.dp, PennyColors.SpruceBorder)
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("YOUR RECOVERY KEY", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = PennyColors.SpruceDeep)
                    Text(
                        text = state.vaultRecoveryKey,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold,
                        fontSize = 15.sp,
                        color = PennyColors.Ink
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(
                            onClick = onShareRecoveryKey,
                            modifier = Modifier.weight(1f),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
                        ) {
                            Text("Download Key", fontSize = 12.5.sp)
                        }
                        OutlinedButton(
                            onClick = onShareVaultBackup,
                            modifier = Modifier.weight(1f)
                        ) {
                            Text("Backup Vault", fontSize = 12.5.sp, color = PennyColors.Spruce)
                        }
                    }
                    TextButton(onClick = onContinue, modifier = Modifier.fillMaxWidth()) {
                        Text("Continue into Penny AI", color = PennyColors.Spruce, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }

        TextButton(
            onClick = { onRestoreVaultClick(username, password) },
            modifier = Modifier.fillMaxWidth()
        ) {
            Text("Restore from Saved .pennyvault File", color = PennyColors.InkSecondary)
        }
        Spacer(modifier = Modifier.height(14.dp))
    }
}

@Composable
fun AlertsSheetContent(
    alerts: List<HouseholdAlert>,
    onAction: (HouseholdAlert) -> Unit,
    onClearAll: () -> Unit,
    onDismiss: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("Proactive Alerts", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = PennyColors.Ink)
            Row {
                TextButton(onClick = onClearAll) { Text("Clear all", color = PennyColors.Spruce) }
                TextButton(onClick = onDismiss) { Text("Done", color = PennyColors.Ink) }
            }
        }
        val unread = alerts.filter { !it.isRead }
        if (unread.isEmpty()) {
            Text("All caught up — Penny is watching your bills and Monday Money Pulse.", color = PennyColors.InkSecondary)
        } else {
            unread.forEach { alert ->
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = PennyColors.SurfaceSubtle
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(alert.title, fontWeight = FontWeight.Bold, fontSize = 14.sp, color = PennyColors.Ink)
                            Text(alert.detail, fontSize = 12.5.sp, color = PennyColors.InkSecondary)
                        }
                        Spacer(modifier = Modifier.width(8.dp))
                        Button(
                            onClick = { onAction(alert) },
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce),
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp)
                        ) {
                            Text(alert.actionLabel, fontSize = 12.sp)
                        }
                    }
                }
            }
        }
        Spacer(modifier = Modifier.height(16.dp))
    }
}
