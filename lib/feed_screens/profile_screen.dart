import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:interview_aid/core/theme/colors.dart';
import 'package:interview_aid/services/interview_profile_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _positionController = TextEditingController();
  final TextEditingController _introController = TextEditingController();
  final List<int> _durationOptions = const [15, 30, 45, 60];
  final List<String> _difficultyOptions = const ["基础", "普通", "严格"];

  bool _isLoading = true;
  String _difficulty = "普通";
  int _durationMinutes = 30;
  String _resumeName = "";
  String _resumeUri = "";

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _positionController.dispose();
    _introController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await InterviewProfileService.loadProfile();
    if (!mounted) {
      return;
    }

    setState(() {
      _nameController.text = profile.candidateName;
      _positionController.text = profile.targetPosition;
      _introController.text = profile.selfIntro;
      _difficulty = _difficultyOptions.contains(profile.difficulty)
          ? profile.difficulty
          : "普通";
      _durationMinutes = _durationOptions.contains(profile.durationMinutes)
          ? profile.durationMinutes
          : 30;
      _resumeName = profile.resumeName;
      _resumeUri = profile.resumeUri;
      _isLoading = false;
    });
  }

  Future<void> _pickResume() async {
    final resume = await InterviewProfileService.pickResume();
    if (!mounted || resume == null) {
      return;
    }

    setState(() {
      _resumeName = resume.name.isEmpty ? "已选择简历" : resume.name;
      _resumeUri = resume.uri;
    });
  }

  Future<void> _saveProfile() async {
    final saved = await InterviewProfileService.saveProfile(
      InterviewProfile(
        candidateName: _nameController.text.trim(),
        targetPosition: _positionController.text.trim(),
        selfIntro: _introController.text.trim(),
        difficulty: _difficulty,
        durationMinutes: _durationMinutes,
        resumeName: _resumeName,
        resumeUri: _resumeUri,
      ),
    );
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(saved ? "个人资料已保存。" : "保存失败，请稍后再试。")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGreen,
      appBar: AppBar(
        backgroundColor: AppColors.lightGreen,
        centerTitle: true,
        title: Text(
          "个人资料",
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 24.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Section(
                      title: "候选人信息",
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: "姓名",
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          TextField(
                            controller: _positionController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: "目标岗位",
                              prefixIcon: Icon(Icons.work_outline),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          TextField(
                            controller: _introController,
                            minLines: 4,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              labelText: "个人背景",
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.notes_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 14.h),
                    _Section(
                      title: "面试设置",
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "回答难度",
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          SegmentedButton<String>(
                            segments: _difficultyOptions
                                .map(
                                  (difficulty) => ButtonSegment<String>(
                                    value: difficulty,
                                    label: Text(difficulty),
                                  ),
                                )
                                .toList(),
                            selected: {_difficulty},
                            onSelectionChanged: (value) {
                              setState(() => _difficulty = value.first);
                            },
                          ),
                          SizedBox(height: 14.h),
                          DropdownButtonFormField<int>(
                            initialValue: _durationMinutes,
                            items: _durationOptions
                                .map(
                                  (minutes) => DropdownMenuItem<int>(
                                    value: minutes,
                                    child: Text("$minutes 分钟"),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _durationMinutes = value);
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: "面试时长",
                              prefixIcon: Icon(Icons.timer_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 14.h),
                    _Section(
                      title: "简历",
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.description_outlined,
                                  color: AppColors.darkGreen),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  _resumeName.isEmpty ? "未上传简历" : _resumeName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12.h),
                          OutlinedButton.icon(
                            onPressed: _pickResume,
                            icon: const Icon(Icons.upload_file),
                            label: const Text("选择简历"),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                    FilledButton.icon(
                      onPressed: _saveProfile,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text("保存资料"),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.darkGreen,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.ivory,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 12.h),
          child,
        ],
      ),
    );
  }
}
