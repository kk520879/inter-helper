import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:interview_aid/core/routes/named_routes.dart';
import 'package:interview_aid/core/theme/colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGreen,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20), color: AppColors.ivory),
        margin: EdgeInsets.symmetric(horizontal: 40.w, vertical: 20.h),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: buildBottomBarElements(
                  title: "模拟面试",
                  iconData: Icons.speaker_notes,
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("模拟面试稍后开放。")),
                    );
                  }),
            ),
            SizedBox(
                height: 30.h,
                child: const VerticalDivider(
                  thickness: 1,
                )),
            Expanded(
              child: buildBottomBarElements(
                title: "正式面试",
                iconData: Icons.work,
                onPressed: () {
                  Navigator.pushNamed(context, Routes.formalInterviewScreen);
                },
              ),
            ),
            SizedBox(
                height: 30.h,
                child: const VerticalDivider(
                  thickness: 1,
                )),
            Expanded(
              child: buildBottomBarElements(
                title: "个人资料",
                iconData: Icons.person,
                onPressed: () {
                  Navigator.pushNamed(context, Routes.profileScreen);
                },
              ),
            ),
          ],
        ),
      ),
      appBar: AppBar(
          centerTitle: true,
          toolbarHeight: 68.h,
          backgroundColor: AppColors.lightGreen,
          title: SizedBox(
            height: 42.h,
            width: 170.w,
            child: Image.asset(
              "assets/images/full_logo.png",
              fit: BoxFit.contain,
            ),
          )),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 16.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: SizedBox(
                    width: 168.w,
                    height: 168.w,
                    child: Image.asset(
                      "assets/images/logo_oG.png",
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                SizedBox(height: 14.h),
                Text(
                  "点击“正式面试”，开始语音问答练习",
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 20.h),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(context, Routes.formalInterviewScreen);
                  },
                  icon: const Icon(Icons.mic),
                  label: const Text("开始正式面试"),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.darkGreen,
                    foregroundColor: Colors.white,
                    minimumSize: Size.fromHeight(48.h),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  CupertinoButton buildBottomBarElements({
    required String title,
    required IconData iconData,
    required VoidCallback onPressed,
  }) {
    return CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                iconData,
                size: 22.sp,
                color: Colors.black,
              ),
              SizedBox(height: 2.h),
              Text(
                title,
                style: TextStyle(
                    color: Colors.black,
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              )
            ],
          ),
        ));
  }
}
