package bot.askpenny.penny.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import bot.askpenny.penny.model.BudgetCategory
import bot.askpenny.penny.model.PennyUiState
import bot.askpenny.penny.ui.components.PennyEmblemBadge
import bot.askpenny.penny.ui.theme.PennyColors

@Composable
fun HomeScreen(
    state: PennyUiState,
    onOpenAlerts: () -> Unit,
    onOpenShare: () -> Unit,
    onAskPenny: () -> Unit,
    onOpenBills: () -> Unit
) {
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                PennyEmblemBadge(size = 34.dp, cornerRadius = 10.dp)
                Spacer(modifier = Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Penny AI",
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = PennyColors.Ink
                    )
                    Text(
                        text = if (state.vaultUsername != null) "Private Vault · ${state.vaultUsername}" else "Family CFO · Daylight Overview",
                        fontSize = 12.5.sp,
                        color = PennyColors.InkSecondary
                    )
                }
                IconButton(onClick = onOpenShare) {
                    Icon(Icons.Rounded.Share, contentDescription = "Share with partner", tint = PennyColors.Spruce)
                }
                Box {
                    IconButton(onClick = onOpenAlerts) {
                        Icon(Icons.Rounded.Notifications, contentDescription = "Alerts", tint = PennyColors.Ink)
                    }
                    if (state.unreadAlertCount > 0) {
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(6.dp)
                                .size(18.dp)
                                .clip(CircleShape)
                                .background(PennyColors.Coral),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = state.unreadAlertCount.toString(),
                                color = Color.White,
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }
            }
        }

        // Safe-to-Spend Hero Card
        item {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(24.dp))
                    .background(
                        Brush.linearGradient(
                            colors = listOf(PennyColors.Spruce, PennyColors.SpruceDeep)
                        )
                    )
                    .padding(20.dp)
            ) {
                Column {
                    Text(
                        text = "SAFE TO SPEND THIS MONTH",
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 0.8.sp,
                        color = Color(0xFFB7E5D3)
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "\$${state.safeToSpendLeft}",
                        fontSize = 40.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        letterSpacing = (-1.0).sp
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "\$${state.totalSpentThisMonth} spent of \$${state.totalMonthlyBudget} AI-managed plan",
                        fontSize = 13.5.sp,
                        color = Color(0xFFDFF4EB)
                    )
                    Spacer(modifier = Modifier.height(14.dp))
                    Surface(
                        onClick = onOpenBills,
                        shape = RoundedCornerShape(12.dp),
                        color = Color.White.copy(alpha = 0.14f)
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 14.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = "Quick savings spotted: \$${state.yearlySavingsFound}/yr",
                                color = Color.White,
                                fontWeight = FontWeight.SemiBold,
                                fontSize = 13.sp
                            )
                            Text(
                                text = "Review ->",
                                color = Color(0xFFA3E8CC),
                                fontWeight = FontWeight.Bold,
                                fontSize = 13.sp
                            )
                        }
                    }
                }
            }
        }

        // Proactive CFO Insight Card
        item {
            Surface(
                shape = RoundedCornerShape(20.dp),
                color = PennyColors.Surface,
                border = BorderStroke(1.dp, PennyColors.Hairline)
            ) {
                Column(modifier = Modifier.padding(18.dp)) {
                    Text(
                        text = "PENNY'S WEEKLY PULSE",
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                        color = PennyColors.Spruce,
                        letterSpacing = 0.7.sp
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "Electric bill is up 14% (\$218.40) and Hulu hasn't been used in 47 days.",
                        fontSize = 15.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = PennyColors.Ink
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Ask Penny to rebalance dining or cancel unused streaming in one tap.",
                        fontSize = 13.sp,
                        color = PennyColors.InkSecondary
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Button(
                            onClick = onAskPenny,
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
                        ) {
                            Text("Ask Penny", fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                        }
                        Surface(
                            onClick = onOpenShare,
                            shape = RoundedCornerShape(12.dp),
                            color = PennyColors.SpruceTint
                        ) {
                            Text(
                                text = "Share Win",
                                color = PennyColors.SpruceDeep,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)
                            )
                        }
                    }
                }
            }
        }

        item {
            Text(
                text = "Top Categories",
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold,
                color = PennyColors.Ink
            )
        }

        items(state.categories.take(4), key = { it.id }) { cat ->
            CategoryCard(cat = cat)
        }
    }
}

@Composable
fun BudgetScreen(
    state: PennyUiState,
    onOpenBuildBudget: () -> Unit,
    onAskPennyRebalance: () -> Unit
) {
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        text = "AI-Managed Budget",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = PennyColors.Ink
                    )
                    Text(
                        text = "Built from real 90-day spending · zero sliders",
                        fontSize = 13.sp,
                        color = PennyColors.InkSecondary
                    )
                }
                Surface(
                    onClick = onOpenBuildBudget,
                    shape = RoundedCornerShape(12.dp),
                    color = PennyColors.SpruceTint
                ) {
                    Text(
                        text = "Tune via Chat",
                        color = PennyColors.SpruceDeep,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp)
                    )
                }
            }
        }

        item {
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = PennyColors.SpruceTint,
                border = BorderStroke(1.dp, PennyColors.SpruceBorder)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Penny's Budget Recommendation",
                            fontWeight = FontWeight.Bold,
                            fontSize = 14.sp,
                            color = PennyColors.SpruceDeep
                        )
                        Spacer(modifier = Modifier.height(3.dp))
                        Text(
                            text = "Total plan: \$${state.totalMonthlyBudget}/mo · Monthly savings runway: \$${state.monthlyIncome - state.totalMonthlyBudget}",
                            fontSize = 12.5.sp,
                            color = PennyColors.InkSecondary
                        )
                    }
                    Spacer(modifier = Modifier.width(10.dp))
                    Button(
                        onClick = onAskPennyRebalance,
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce),
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp)
                    ) {
                        Text("Balance", fontSize = 12.sp)
                    }
                }
            }
        }

        items(state.categories, key = { it.id }) { cat ->
            CategoryCard(cat = cat)
        }
    }
}

@Composable
private fun CategoryCard(cat: BudgetCategory) {
    Surface(
        shape = RoundedCornerShape(18.dp),
        color = PennyColors.Surface,
        border = BorderStroke(1.dp, PennyColors.Hairline)
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = cat.name,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = PennyColors.Ink
                )
                Text(
                    text = "\$${cat.spent} / \$${cat.monthlyLimit}",
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (cat.isOver) PennyColors.Coral else PennyColors.Spruce
                )
            }
            Spacer(modifier = Modifier.height(8.dp))
            LinearProgressIndicator(
                progress = { cat.progress.coerceIn(0f, 1f) },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(7.dp)
                    .clip(RoundedCornerShape(4.dp)),
                color = if (cat.isOver) PennyColors.Coral else PennyColors.Spruce,
                trackColor = PennyColors.SurfaceSubtle
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = cat.aiNote,
                fontSize = 12.5.sp,
                color = PennyColors.InkSecondary
            )
        }
    }
}
