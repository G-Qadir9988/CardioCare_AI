import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:lottie/lottie.dart';
import 'widgets/bottom_fade_scroll.dart';
import 'widgets/horizontal_scroll_indicator.dart';

class HeartHealthyNutritionScreen extends StatefulWidget {
  const HeartHealthyNutritionScreen({super.key});

  @override
  State<HeartHealthyNutritionScreen> createState() => _HeartHealthyNutritionScreenState();
}

class _HeartHealthyNutritionScreenState extends State<HeartHealthyNutritionScreen> {
  // Controller shared between the horizontal nutrition-video carousel and
  // the scroll-position indicator bar rendered just beneath it.
  final ScrollController _videoScrollController = ScrollController();

  @override
  void dispose() {
    _videoScrollController.dispose();
    super.dispose();
  }

  Future<void> _launchYouTubeVideo(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F2042);
    const Color tealHeader = Color(0xFF0D9488);
    const Color surfaceBg = Color(0xFFF8FAFC);

    final List<Map<String, String>> nutritionVideos = [
      {
        'title': 'Mediterranean Diet Guide',
        'subtitle': 'Heart-healthy foods explained',
        'duration': '5:11',
        'url': 'https://youtu.be/2N0cRpuWz5U',
        'thumbnail': 'https://img.youtube.com/vi/2N0cRpuWz5U/hqdefault.jpg',
      },
      {
        'title': 'DASH Diet for Hypertension',
        'subtitle': 'Lower blood pressure naturally',
        'duration': '4:45',
        'url': 'https://youtu.be/TDS7Lq2g3CE',
        'thumbnail': 'https://img.youtube.com/vi/TDS7Lq2g3CE/hqdefault.jpg',
      },
      {
        'title': 'Foods that Unclog Arteries',
        'subtitle': 'Clean arteries & lower cholesterol',
        'duration': '6:20',
        'url': 'https://youtu.be/SBtRkjXSMmk',
        'thumbnail': 'https://img.youtube.com/vi/SBtRkjXSMmk/hqdefault.jpg',
      },
      {
        'title': 'Sodium & Heart Health',
        'subtitle': 'Managing salt intake & BP',
        'duration': '3:40',
        'url': 'https://youtu.be/_f4ArgoSmoM',
        'thumbnail': 'https://img.youtube.com/vi/_f4ArgoSmoM/hqdefault.jpg',
      },
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // -------------------------------------------------------------
          // 🔝 APP BAR HEADER
          // -------------------------------------------------------------
          SliverAppBar(
            pinned: true,
            expandedHeight: 130.0,
            backgroundColor: primaryNavy,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
              tooltip: 'Back',
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline_rounded, color: Colors.white70),
                onPressed: () => _showNutritionInfo(context),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 56, bottom: 16, right: 16),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: Lottie.asset(
                      'assets/animations/nutrition.json',
                      fit: BoxFit.contain,
                      repeat: true,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.favorite_outline_rounded, color: Color(0xFF2DD4BF), size: 20);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Heart Healthy Nutrition',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Eat better. Protect your heart.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0F2042), Color(0xFF134E4A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),

          // -------------------------------------------------------------
          // 📋 MAIN BODY CONTENT
          // -------------------------------------------------------------
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. TOP ROW: DAILY GOALS & HEALTHY PLATE
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildDailyGoalsCard()),
                      const SizedBox(width: 12),
                      Expanded(child: _buildHealthyPlateCard()),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 2. MIDDLE ROW: HEALTHY FOODS VS FOODS TO LIMIT
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildHealthyFoodsCard()),
                      const SizedBox(width: 12),
                      Expanded(child: _buildFoodsToLimitCard()),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 3. BOTTOM ROW: MEAL IDEAS & BETTER CHOICES
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildMealIdeasCard()),
                      const SizedBox(width: 12),
                      Expanded(child: _buildBetterChoicesCard()),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // 4. 🎥 NUTRITION VIDEO TUTORIALS CAROUSEL
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.play_circle_filled_rounded,
                          color: Color(0xFFDC2626),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "NUTRITION VIDEO GUIDES",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  SizedBox(
                    height: 215,
                    child: ListView.separated(
                      controller: _videoScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: nutritionVideos.length,
                      separatorBuilder: (ctx, idx) => const SizedBox(width: 14),
                      itemBuilder: (ctx, idx) {
                        final vid = nutritionVideos[idx];
                        return _buildVideoCard(
                          title: vid['title']!,
                          subtitle: vid['subtitle']!,
                          duration: vid['duration']!,
                          thumbnailUrl: vid['thumbnail']!,
                          onTap: () => _launchYouTubeVideo(vid['url']!),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  HorizontalScrollIndicator(controller: _videoScrollController),

                  const SizedBox(height: 35),
                ],
              ),
            ),
          ),
        ],
      ),
          ),
    );
  }

  // -------------------------------------------------------------
  // 🧱 SECTION WIDGETS
  // -------------------------------------------------------------

  // 1. Daily Goals
  Widget _buildDailyGoalsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.water_drop_outlined, color: Color(0xFF0284C7), size: 18),
              SizedBox(width: 6),
              Text(
                "Daily Nutrition Goals",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2042)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildGoalRow("Fruits & Veggies", "320", "/ 400 g", 0.8, const Color(0xFF10B981), "🥦"),
          const SizedBox(height: 10),
          _buildGoalRow("Water", "5", "/ 8 glasses", 0.62, const Color(0xFF0EA5E9), "💧"),
          const SizedBox(height: 10),
          _buildGoalRow("Whole Grains", "2", "/ 3 serv", 0.66, const Color(0xFFF59E0B), "🌾"),
          const SizedBox(height: 10),
          _buildGoalRow("Sodium", "1.4", "/ 2.0 g", 0.70, const Color(0xFFEF4444), "🧂"),
          const SizedBox(height: 10),
          _buildGoalRow("Added Sugar", "32", "/ 50 g", 0.64, const Color(0xFFEC4899), "🍬"),
          const SizedBox(height: 8),
          Text(
            "ⓘ Goals based on standard dietary limits.",
            style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalRow(String title, String val, String total, double progress, Color color, String emoji) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 11)),
                const SizedBox(width: 4),
                Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
            RichText(
              text: TextSpan(
                text: val,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),
                children: [
                  TextSpan(text: total, style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500, fontWeight: FontWeight.normal)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 5,
          ),
        ),
      ],
    );
  }

  // 2. Healthy Plate
  Widget _buildHealthyPlateCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.pie_chart_outline_rounded, color: Color(0xFF0D9488), size: 18),
              SizedBox(width: 6),
              Text(
                "Healthy Plate",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F2042)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Plate Graphic / Proportions
          Container(
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const SweepGradient(
                colors: [
                  Color(0xFF10B981), // 50% Veggies
                  Color(0xFF10B981),
                  Color(0xFFF59E0B), // 25% Grains
                  Color(0xFFF59E0B),
                  Color(0xFF0284C7), // 25% Protein
                  Color(0xFF0284C7),
                ],
                stops: [0.0, 0.5, 0.5, 0.75, 0.75, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Text("🍽️", style: TextStyle(fontSize: 22)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildPlateLegend(const Color(0xFF10B981), "½ Plate", "Vegetables & Fruits"),
          const SizedBox(height: 4),
          _buildPlateLegend(const Color(0xFFF59E0B), "¼ Plate", "Whole Grains"),
          const SizedBox(height: 4),
          _buildPlateLegend(const Color(0xFF0284C7), "¼ Plate", "Healthy Protein"),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.cyan.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFF0284C7), size: 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    "Choose minimally processed foods and keep balanced portions.",
                    style: TextStyle(fontSize: 9.5, color: Colors.blueGrey.shade800),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlateLegend(Color color, String portion, String label) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(portion, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(width: 4),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 10.5, color: Colors.black87))),
      ],
    );
  }

  // 3. Healthy Foods
  Widget _buildHealthyFoodsCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981), size: 16),
              SizedBox(width: 4),
              Text("Healthy Foods", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF10B981))),
            ],
          ),
          const SizedBox(height: 10),
          _buildFoodCategoryItem("🍎 🍊 🫐", "Fruits", "Apple, Berries, Guava"),
          _buildFoodCategoryItem("🥬 🥕 🥦", "Vegetables", "Spinach, Carrot, Tomato"),
          _buildFoodCategoryItem("🌾 🍚 🍞", "Whole Grains", "Oats, Brown Rice, Roti"),
          _buildFoodCategoryItem("🐟 🍗 🫘", "Proteins", "Fish, Chicken, Lentils"),
          _buildFoodCategoryItem("🫒 🥑 🥜", "Healthy Fats", "Olive Oil, Nuts, Seeds"),
        ],
      ),
    );
  }

  // 4. Foods to Limit
  Widget _buildFoodsToLimitCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.highlight_off_rounded, color: Color(0xFFEF4444), size: 16),
              SizedBox(width: 4),
              Text("Foods to Limit", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFFEF4444))),
            ],
          ),
          const SizedBox(height: 10),
          _buildFoodCategoryItem("🍟 🧂 🥫", "High Sodium", "Chips, Pickles, Canned", isWarning: true),
          _buildFoodCategoryItem("🧈 🍖 🥓", "Saturated Fat", "Butter, Ghee, Fatty Meats", isWarning: true),
          _buildFoodCategoryItem("🍩 🥐 🥞", "Trans Fat", "Bakery Goods, Fried Foods", isWarning: true),
          _buildFoodCategoryItem("🥤 🍰 🍫", "Added Sugar", "Sodas, Sweets, Biscuits", isWarning: true),
        ],
      ),
    );
  }

  Widget _buildFoodCategoryItem(String emojis, String title, String desc, {bool isWarning = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emojis, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isWarning ? const Color(0xFFDC2626) : const Color(0xFF0F2042),
                  ),
                ),
                Text(desc, style: TextStyle(fontSize: 9.5, color: Colors.grey.shade600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 5. Healthy Meal Ideas
  Widget _buildMealIdeasCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.restaurant_menu_rounded, color: Color(0xFF0284C7), size: 16),
              SizedBox(width: 4),
              Text("Healthy Meal Ideas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F2042))),
            ],
          ),
          const SizedBox(height: 10),
          _buildMealRow("🍳 Breakfast", "Oatmeal + Fruit / Whole Wheat Roti + Egg"),
          _buildMealRow("🥗 Lunch", "Grilled Chicken Salad / Dal + Brown Rice"),
          _buildMealRow("🐟 Dinner", "Grilled Fish + Veggies / Dal + Roti"),
          _buildMealRow("🥜 Snacks", "Apple / Unsalted Almonds / Low-Fat Yogurt"),
        ],
      ),
    );
  }

  Widget _buildMealRow(String title, String items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0F2042))),
          Text(items, style: TextStyle(fontSize: 9.5, color: Colors.blueGrey.shade700)),
        ],
      ),
    );
  }

  // 6. Better Choices Table
  Widget _buildBetterChoicesCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: Color(0xFF0D9488), size: 16),
              SizedBox(width: 4),
              Text("Better Swaps", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F2042))),
            ],
          ),
          const SizedBox(height: 10),
          _buildSwapRow("🥤 Soft Drink", "💧 Water / Lemon"),
          _buildSwapRow("🍟 Potato Chips", "🥜 Unsalted Nuts"),
          _buildSwapRow("🍞 White Bread", "🌾 Whole Grain"),
          _buildSwapRow("🍗 Fried Chicken", "🥗 Grilled Chicken"),
          _buildSwapRow("🧈 Ghee / Butter", "🫒 Olive Oil"),
          _buildSwapRow("🍚 White Rice", "🌾 Brown Rice"),
        ],
      ),
    );
  }

  Widget _buildSwapRow(String from, String to) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(from, style: TextStyle(fontSize: 9.5, color: Colors.red.shade700))),
          const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.grey),
          Expanded(child: Text(to, textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Colors.green.shade800))),
        ],
      ),
    );
  }

  // 7. Video Card Widget
  Widget _buildVideoCard({
    required String title,
    required String subtitle,
    required String duration,
    required String thumbnailUrl,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 230,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Image.network(
                      thumbnailUrl,
                      height: 115,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (ctx, err, stack) => Container(
                        height: 115,
                        color: const Color(0xFF0F2042),
                        alignment: Alignment.center,
                        child: const Icon(Icons.videocam_rounded, color: Colors.white54, size: 36),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        duration,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F2042)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: Colors.blueGrey.shade600),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Text(
                          "Watch Video",
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
                        ),
                        SizedBox(width: 3),
                        Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Color(0xFFDC2626)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNutritionInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Nutrition Information", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text(
          "These nutrition guidelines align with standard cardiological recommendations (DASH and Mediterranean dietary patterns) for maintaining healthy blood pressure and reducing cholesterol.",
          style: TextStyle(fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }
}