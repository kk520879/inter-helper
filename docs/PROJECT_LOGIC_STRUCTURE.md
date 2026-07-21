# InterviewAid 项目逻辑结构文档

## 1. 项目目标

InterviewAid 的目标不是“辅助作弊”，而是一个语音驱动的 AI 面试练习系统。

它的核心闭环是：

1. AI 用语音发起面试问题。
2. 用户用语音回答。
3. 系统把用户回答转成文字。
4. LLM 根据回答进行追问、换题、评价或总结。
5. AI 再通过语音说出下一句。

所以它更像一个“会说话的面试官”，而不是“帮你背答案的工具”。

## 2. 核心能力

- AI 提问与追问
- 用户语音回答
- 语音转文字
- 文字转语音
- 对话历史管理
- 面试过程计时
- 面试结果摘要与改进建议

## 3. 当前项目结构

现有代码已经具备 Flutter 页面、Cubit、Repository、路由和基础资源，适合作为底座继续改造。

| 路径 | 作用 |
| --- | --- |
| `lib/main.dart` | 应用入口，加载环境变量，注册全局 Cubit |
| `lib/core/routes/` | 路由常量与路由生成 |
| `lib/feed_screens/` | 首页、面试页、结果页 |
| `lib/cubits/` | 语音、文本、计时、AI 会话状态 |
| `lib/data/repositories/` | 模型和语音服务封装层 |
| `lib/constants/model_tuning.dart` | prompt 调优入口 |
| `assets/` | 图片、字体等静态资源 |
| `android/ ios/ macos/ linux/ windows/ web/` | 平台壳与配置 |

## 4. 推荐的目标页面结构

### 4.1 HomeScreen

用途：
- 进入面试练习
- 选择模式，例如：
  - 自由练习
  - 模拟正式面试
  - 题库面试

### 4.2 InterviewRoomScreen

建议把当前 `FormalInterviewScreen` 语义改成这个角色。

用途：
- AI 用 TTS 播报问题
- 用户按键或自动开始回答
- STT 实时显示转写
- 展示当前轮次、计时器、录音状态
- 提供重听、重问、跳过、结束按钮

### 4.3 InterviewFeedbackScreen

建议把当前 `ResponseScreen` 改成这个角色，或者直接并入面试房间。

用途：
- 展示本轮回答摘要
- 展示 AI 对回答的评价
- 显示下一题或结束提示
- 展示可改进点

## 5. 会话状态流

建议使用一个统一的会话状态机，而不是“回答助手”模式。

| 状态 | 含义 |
| --- | --- |
| `idle` | 未开始 |
| `aiSpeaking` | AI 正在提问 |
| `listening` | 正在听用户回答 |
| `transcribing` | 正在把语音转成文字 |
| `thinking` | LLM 正在分析回答 |
| `feedbackSpeaking` | AI 正在播报反馈或追问 |
| `sessionSummary` | 面试结束，展示总结 |
| `error` | 出错 |

推荐的 turn-taking 顺序：

```text
AI 提问 -> 用户回答 -> STT 转写 -> LLM 分析 -> AI 追问/反馈 -> 下一轮
```

## 6. 模块职责

### 6.1 语音输入层

负责把用户说的话变成文字。

建议职责：
- 请求麦克风权限
- 开始监听
- 停止监听
- 处理识别失败和静音

现有对应文件：
- `lib/cubits/speech_recognition_cubit/speech_recognition_cubit.dart`
- `lib/cubits/speech_text_cubit/speech_text_cubit.dart`

### 6.2 语音输出层

负责把 AI 生成的提问、追问、评价播报出来。

建议新增：
- `TtsCubit`
- `SpeechSynthesisService`

如果使用云端 TTS API，建议把它封装到 Repository 或 Service 层。

### 6.3 会话控制层

负责整场面试的节奏。

建议职责：
- 当前轮次
- 当前问题
- 用户回答
- AI 反馈
- 历史消息
- 结束条件

现有文件里最接近的是：
- `lib/cubits/formal_interview_response_cubit/formal_interview_response_cubit.dart`

但它现在更像“回答生成器”，建议重构成“面试会话控制器”。

### 6.4 模型层

负责根据上下文生成：
- 问题
- 追问
- 反馈
- 总结

现有文件：
- `lib/data/repositories/formal_interview_response_repository.dart`
- `lib/constants/model_tuning.dart`

这里的 prompt 方向要改成：
- AI 是面试官
- 一次只问一个问题
- 根据回答做追问或换题
- 最后给出结构化反馈

## 7. 推荐的数据流

```text
HomeScreen
  -> 进入面试房间
  -> AI 通过 TTS 播放第一题
  -> 用户回答
  -> STT 把语音转成文字
  -> 会话控制层收集回答与上下文
  -> LLM 生成下一句
  -> TTS 播放下一题 / 反馈
  -> 进入下一轮
  -> 最后生成总结页
```

## 8. 现有代码如何迁移到新目标

| 现有文件 | 建议角色 |
| --- | --- |
| `HomeScreen` | 入口页，保留 |
| `FormalInterviewScreen` | 改造成 AI 面试房间 |
| `ResponseScreen` | 改造成反馈页或总结页 |
| `SpeechRecognitionCubit` | 用户语音输入状态 |
| `SpeechTextCubit` | 用户回答转写文本 |
| `TimerCubit` | 面试计时器 |
| `FormalInterviewResponseCubit` | 改造成会话控制器 |
| `FormalInterviewResponseRepository` | 改造成面试会话 / 模型服务层 |
| `model_tuning.dart` | AI 面试官 prompt |

## 9. 关键接口建议

建议抽象三类服务：

### 9.1 STT Service

职责：
- 开始识别
- 停止识别
- 输出实时转写

### 9.2 TTS Service

职责：
- 播报 AI 提问
- 播报反馈
- 支持暂停、停止、重播

### 9.3 LLM Service

职责：
- 接收对话历史
- 生成下一轮问题
- 生成最终反馈

## 10. 环境变量建议

为了适配多个供应商，建议使用更通用的变量名：

- `LLM_API_KEY`
- `STT_API_KEY`
- `TTS_API_KEY`

如果某项能力使用本地插件实现，就把对应 key 设计成可选。

## 11. 交互细节建议

- AI 提问时要有明显的播报状态。
- 用户回答时要有实时转写。
- 支持一句话未说完时的连续监听。
- 支持“重听上一题”。
- 支持“重新提问”。
- 支持“结束并总结”。
- 支持最终导出面试摘要。

## 12. 风险点

- 只做 STT 不做 TTS，会退化成普通问答界面。
- 只做 TTS 不做 STT，会失去面试交互感。
- 不保留对话历史，AI 会一直像新题库，不像真正面试官。
- 没有会话状态机，页面会很乱。
- 麦克风权限和语音识别权限是必需项。
- 如果 AI 播报时用户插话，要考虑是否支持打断。

## 13. 建议的最终体验

最终产品应该像这样：

```text
AI：你好，我们开始今天的模拟面试。先做一个自我介绍。
用户：......
系统：转写用户回答
AI：你刚才提到项目管理，我想追问一下你是怎么推动协作的？
用户：......
AI：好的，最后一个问题是...
```

这才是这个项目真正想要的方向。

