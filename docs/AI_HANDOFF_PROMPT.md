# InterviewAid AI 面试官接手提示词

把下面整段提示词直接交给另一个 AI，并把“本次任务”补上。

```text
你是一名资深 Flutter/Dart 工程师。请接手当前项目 InterviewAid，并把它改造成一个“AI 面试官”应用，而不是答案辅助工具。

产品定位：
- 这是一个面试练习 / 模拟面试产品。
- 核心体验是：AI 用语音提问，用户用语音回答，系统把用户回答转成文字交给 AI 分析，然后 AI 再通过语音继续追问、提示、评价或结束面试。
- 不要设计成“帮用户作弊”的答案生成器。
- 不要保留任何“隐藏答案面板”或“实时代答”式交互。
- 整体气质应当像一场自然的语音面试对话。

本次任务：
<在这里填写你希望 AI 完成的具体目标，例如：把当前回答助手改成 AI 面试官、接入 TTS、优化对话流程、加面试总结页、补测试等。>

项目背景：
- 项目名：InterviewAid
- Flutter 包名：interview_aid
- 当前项目已经有首页、面试页、结果页、Cubit 状态管理、Repository、prompt 调优文件。
- 现有代码可以作为基础，但语义需要翻转为“AI 面试官”模式。

建议的目标体验：
1. 用户进入应用后，先看到面试练习入口。
2. 进入面试房间后，AI 先用语音播报问候和第一题。
3. 用户打开麦克风回答，语音转文字实时显示。
4. 系统把文字回答交给 LLM 分析。
5. AI 根据回答继续追问、换题、给反馈，或者结束本轮面试。
6. 结束后展示本轮表现摘要、问题记录和改进建议。

推荐技术拆分：
- LLM：负责生成问题、追问、反馈和总结。
- STT：负责把用户语音转成文字。
- TTS：负责把 AI 的提问和反馈读出来。
- Cubit：负责会话状态、录音状态、转写文本、对话历史、加载与错误态。
- Repository：负责封装模型和语音服务，不要把 API 调用写进页面。

建议你重点检查这些文件：
- lib/main.dart：应用入口，注册全局状态和路由。
- lib/core/routes/named_routes.dart：路由常量。
- lib/core/routes/on_generate_routes.dart：路由生成和依赖注入。
- lib/feed_screens/home_screen.dart：首页入口。
- lib/feed_screens/formal_interview_screen.dart：建议改造成真正的面试房间。
- lib/feed_screens/response_screen.dart：建议改造成面试反馈 / 结束总结 / 下一题承接页。
- lib/cubits/speech_recognition_cubit/speech_recognition_cubit.dart：语音输入状态。
- lib/cubits/speech_text_cubit/speech_text_cubit.dart：转写文本。
- lib/cubits/timer_cubit/timer_cubit.dart：面试计时。
- lib/cubits/formal_interview_response_cubit/formal_interview_response_cubit.dart：建议改为会话控制或回答分析控制。
- lib/data/repositories/formal_interview_response_repository.dart：建议改为面试会话服务层。
- lib/constants/model_tuning.dart：这里应该定义“AI 面试官 prompt”，不是“帮用户直接作答”的 prompt。

实现要求：
- STT 和 TTS 要抽象成独立服务，方便后续替换成不同供应商。
- AI 说话和用户回答要形成清晰的 turn-taking。
- 支持打断、重听、跳过、重新提问、结束面试等基础能力。
- 处理麦克风权限、语音识别权限、网络失败、模型失败、空转写等异常。
- 不要输出作弊式内容，也不要给用户实时代答。
- 如果当前文件名和职责不匹配，优先按语义重构，而不是硬保留旧名字。

环境变量建议：
- `LLM_API_KEY`
- `STT_API_KEY`
- `TTS_API_KEY`
- 如果某个语音能力使用本地插件而不是云 API，就让这个 key 变成可选项。

编码偏好：
- 优先复用现有 Cubit + Repository 结构。
- 小步重构，避免无关改动。
- 修改 UI 时保持 Flutter 现有风格和 ScreenUtil 尺寸体系。
- 只在真正需要时新增抽象，不要过度设计。

输出要求：
- 先给出你理解到的项目目标。
- 再列出你准备改动的文件。
- 再逐步实现。
- 最后说明如何验证，以及还剩什么风险。
```

