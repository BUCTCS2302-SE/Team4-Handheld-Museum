import { router } from '@kit.ArkUI'
import { httpPostRaw } from '../common/utils/HttpUtil'
import { API } from '../common/constants/ApiConstants'
import { QaAskRequest, QaAskResponse, QaCandidate, QaFeedbackRequest, QaSource, ChatMessage } from '../mode/type'

@Entry
@Component
struct VoiceQaPage {
  @State inputText: string = ''
  @State isLoading: boolean = false
  @State objectId: string = ''
  @State sessionId: string = ''
  @State messages: ChatMessage[] = []
  private scroller: Scroller = new Scroller()

  async aboutToAppear() {
    const params = router.getParams() as Record<string, string>
    if (params && params['objectId']) {
      this.objectId = params['objectId']
    }
    this.sessionId = `app-session-${Date.now()}`
  }

  generateSessionId(): string {
    return `app-session-${Date.now()}`
  }

  async submitQuestion() {
    if (!this.inputText.trim() || this.isLoading) {
      return
    }
    const question = this.inputText.trim()
    this.inputText = ''
    this.isLoading = true

    // 添加用户消息
    this.messages.push({ role: 'user', question: question })

    try {
      const qaRequest: QaAskRequest = {
        question: question,
        objectId: this.objectId || undefined,
        sessionId: this.sessionId,
        sourceClient: 'app',
      }
      const result = await httpPostRaw<QaAskResponse>(API.QA_ASK, qaRequest, 60000)

      console.info(`[QA] Response received: status=${result.status}, qaLogId=${result.qaLogId}, answer=${result.answer?.substring(0, 50)}`)

      if (result.sessionId) {
        this.sessionId = result.sessionId
      }
      if (result.resolvedObject?.objectId) {
        this.objectId = result.resolvedObject.objectId
      }

      // 添加助手消息
      const assistantMsg: ChatMessage = {
        role: 'assistant',
        qaLogId: result.qaLogId || '',
        needFeedback: result.needFeedback || false,
        status: result.status,
      }

      if (result.status === 'answered') {
        assistantMsg.answer = result.answer || '暂无回答'
        assistantMsg.factContent = result.factContent || ''
        assistantMsg.supplementalContent = result.supplementalContent || ''
        assistantMsg.sources = result.sources || []
        assistantMsg.relatedArtifacts = result.relatedArtifacts || []
      } else if (result.status === 'need_clarification') {
        assistantMsg.candidates = result.resolvedObject?.candidates || []
        assistantMsg.answer = '请选择您想了解的文物：'
      } else if (result.status === 'no_data') {
        assistantMsg.answer = '暂无相关数据，请尝试其他问题。'
      } else if (result.status === 'unsupported') {
        assistantMsg.answer = '该问题类型暂不支持，请尝试其他问题。'
      } else if (result.status === 'error') {
        assistantMsg.answer = '系统处理异常，请稍后重试。'
      } else {
        assistantMsg.answer = result.answer || '暂无回答'
      }

      this.messages.push(assistantMsg)
    } catch (e) {
      const errMsg = e instanceof Error ? e.message : String(e)
      console.error(`[QA] Request failed: ${errMsg}`)
      this.messages.push({
        role: 'assistant',
        answer: `获取回答失败：${errMsg}`,
        status: 'error',
      })
    }
    this.isLoading = false

    // 滚动到底部
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom)
    }, 100)
  }

  async selectCandidate(candidate: QaCandidate, msgIndex: number) {
    this.objectId = candidate.objectId
    // 更新该消息：移除候选列表，添加选择提示
    this.messages[msgIndex].candidates = []
    this.messages[msgIndex].answer = `已选择：${candidate.title}`

    // 用选中的objectId重新提交原始问题
    const lastUserQuestion = this.getLastUserQuestion()
    if (lastUserQuestion) {
      this.inputText = lastUserQuestion
      this.submitQuestion()
    }
  }

  getLastUserQuestion(): string {
    for (let i = this.messages.length - 1; i >= 0; i--) {
      if (this.messages[i].role === 'user' && this.messages[i].question) {
        return this.messages[i].question!
      }
    }
    return ''
  }

  async submitFeedback(msgIndex: number, feedbackType: string) {
    const msg = this.messages[msgIndex]
    if (!msg.qaLogId) {
      return
    }
    try {
      const request: QaFeedbackRequest = {
        qaLogId: msg.qaLogId,
        feedbackType: feedbackType,
        sourceClient: 'app',
      }
      await httpPostRaw<Record<string, Object>>(API.QA_FEEDBACK, request, 30000)
      msg.feedbackSubmitted = feedbackType
    } catch (e) {
    }
  }

  startNewSession() {
    this.sessionId = this.generateSessionId()
    this.messages = []
    this.objectId = ''
    this.inputText = ''
  }

  @Builder
  UserMessageBuilder(msg: ChatMessage) {
    Row() {
      Column() {
        Text(msg.question || '')
          .fontSize(15)
          .fontColor('#FFFFFF')
          .lineHeight(24)
      }
      .padding(12)
      .backgroundColor('#C62828')
      .borderRadius({ topLeft: 16, topRight: 4, bottomLeft: 16, bottomRight: 16 })
      .constraintSize({ maxWidth: '75%' })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .padding({ right: 16 })
  }

  @Builder
  AssistantMessageBuilder(msg: ChatMessage, msgIndex: number) {
    Row() {
      Column() {
        // 回答文本
        if (msg.answer) {
          Text(msg.answer)
            .fontSize(15)
            .fontColor('#333333')
            .lineHeight(24)
            .width('100%')
        }

        // 数据库事实内容
        if (msg.factContent) {
          Column() {
            Row() {
              Text('数据库事实')
                .fontSize(12)
                .fontColor('#1565C0')
                .fontWeight(FontWeight.Bold)
            }
            .margin({ bottom: 4 })

            Text(msg.factContent)
              .fontSize(13)
              .fontColor('#333333')
              .lineHeight(20)
          }
          .width('100%')
          .padding(10)
          .backgroundColor('#E3F2FD')
          .borderRadius(8)
          .margin({ top: 10 })
        }

        // 大模型补充说明
        if (msg.supplementalContent) {
          Column() {
            Row() {
              Text('AI补充')
                .fontSize(12)
                .fontColor('#6A1B9A')
                .fontWeight(FontWeight.Bold)
            }
            .margin({ bottom: 4 })

            Text(msg.supplementalContent)
              .fontSize(13)
              .fontColor('#333333')
              .lineHeight(20)
          }
          .width('100%')
          .padding(10)
          .backgroundColor('#F3E5F5')
          .borderRadius(8)
          .margin({ top: 8 })
        }

        // 来源信息
        if (msg.sources && msg.sources.length > 0) {
          Column() {
            Text('信息来源')
              .fontSize(12)
              .fontColor('#888888')
              .fontWeight(FontWeight.Bold)
              .margin({ bottom: 4 })

            ForEach(msg.sources, (source: QaSource) => {
              Row() {
                Text(source.sourceName || '')
                  .fontSize(12)
                  .fontColor('#666666')
                if (source.confidence) {
                  Text(`  置信度: ${(source.confidence * 100).toFixed(0)}%`)
                    .fontSize(11)
                    .fontColor('#999999')
                }
              }
              .width('100%')
              .margin({ top: 2 })
            })
          }
          .width('100%')
          .padding(8)
          .backgroundColor('#F5F5F5')
          .borderRadius(6)
          .margin({ top: 8 })
        }

        // 候选文物选择
        if (msg.candidates && msg.candidates.length > 0) {
          Column() {
            ForEach(msg.candidates, (candidate: QaCandidate) => {
              Row() {
                Column() {
                  Text(candidate.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#333333')
                  if (candidate.museumName) {
                    Text(candidate.museumName)
                      .fontSize(12)
                      .fontColor('#666666')
                      .margin({ top: 2 })
                  }
                  if (candidate.dynastyName) {
                    Text(candidate.dynastyName)
                      .fontSize(12)
                      .fontColor('#666666')
                      .margin({ top: 2 })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text('选择')
                  .fontSize(13)
                  .fontColor('#FFFFFF')
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(12)
                  .backgroundColor('#C62828')
              }
              .width('100%')
              .padding(10)
              .backgroundColor('#FFF5F5')
              .borderRadius(8)
              .margin({ top: 8 })
              .onClick(() => { this.selectCandidate(candidate, msgIndex) })
            })
          }
          .margin({ top: 8 })
        }

        // 反馈按钮
        if (msg.needFeedback && msg.qaLogId) {
          Row() {
            Text('有帮助')
              .fontSize(12)
              .fontColor(msg.feedbackSubmitted === 'helpful' ? '#999999' : '#4CAF50')
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor(msg.feedbackSubmitted === 'helpful' ? '#F0F0F0' : '#E8F5E9')
              .onClick(() => {
                if (!msg.feedbackSubmitted) {
                  this.submitFeedback(msgIndex, 'helpful')
                }
              })

            Text('不准确')
              .fontSize(12)
              .fontColor(msg.feedbackSubmitted === 'inaccurate' ? '#999999' : '#F44336')
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor(msg.feedbackSubmitted === 'inaccurate' ? '#F0F0F0' : '#FFEBEE')
              .margin({ left: 8 })
              .onClick(() => {
                if (!msg.feedbackSubmitted) {
                  this.submitFeedback(msgIndex, 'inaccurate')
                }
              })
          }
          .margin({ top: 8 })
        }
      }
      .padding(12)
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 4, topRight: 16, bottomLeft: 16, bottomRight: 16 })
      .constraintSize({ maxWidth: '85%' })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .padding({ left: 16 })
  }

  build() {
    Column() {
      // 顶部导航栏
      Row() {
        Image($r('sys.media.ohos_ic_public_arrow_left'))
          .width(24)
          .height(24)
          .onClick(() => { router.back() })

        Text('智能问答')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .margin({ left: 12 })

        Blank()

        Text('新会话')
          .fontSize(14)
          .fontColor('#C62828')
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor('#FFF5F5')
          .onClick(() => { this.startNewSession() })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .backgroundColor('#FFFFFF')

      // 聊天消息区域
      List({ scroller: this.scroller }) {
        // 空状态提示
        if (this.messages.length === 0 && !this.isLoading) {
          ListItem() {
            Column() {
              Text('向AI助手提问关于文物的问题')
                .fontSize(16)
                .fontColor('#999999')
                .margin({ bottom: 20 })

              // 推荐问题
              ForEach(['这件文物是什么年代的？', '这件文物的材质是什么？', '这件文物是如何制作的？', '这件文物收藏在哪里？'], (q: string) => {
                Text(q)
                  .fontSize(14)
                  .fontColor('#C62828')
                  .padding({ left: 16, right: 16, top: 10, bottom: 10 })
                  .backgroundColor('#FFF5F5')
                  .borderRadius(20)
                  .margin({ bottom: 8 })
                  .onClick(() => {
                    this.inputText = q
                    this.submitQuestion()
                  })
              })
            }
            .width('100%')
            .padding({ top: 60, left: 40, right: 40 })
            .alignItems(HorizontalAlign.Center)
          }
        }

        // 消息列表
        ForEach(this.messages, (msg: ChatMessage, index?: number) => {
          ListItem() {
            Column() {
              if (msg.role === 'user') {
                this.UserMessageBuilder(msg)
              } else {
                this.AssistantMessageBuilder(msg, index ?? 0)
              }
            }
            .margin({ top: 12 })
          }
        }, (msg: ChatMessage, index?: number) => `${index}_${msg.role}`)

        // 加载中
        if (this.isLoading) {
          ListItem() {
            Row() {
              LoadingProgress().width(24).height(24).color('#C62828')
              Text('AI正在思考...').fontSize(13).fontColor('#999999').margin({ left: 8 })
            }
            .padding({ left: 16, top: 12 })
          }
        }
      }
      .layoutWeight(1)
      .padding({ top: 8 })
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)

      // 底部输入区域
      Row() {
        TextInput({ placeholder: '输入你的问题...', text: this.inputText })
          .layoutWeight(1)
          .height(40)
          .borderRadius(20)
          .backgroundColor('#F5F5F5')
          .onChange((value: string) => { this.inputText = value })
          .onSubmit(() => { this.submitQuestion() })

        Button('发送')
          .height(40)
          .borderRadius(20)
          .backgroundColor(this.isLoading || !this.inputText.trim() ? '#CCCCCC' : '#C62828')
          .fontColor('#FFFFFF')
          .fontSize(14)
          .margin({ left: 8 })
          .enabled(!this.isLoading && this.inputText.trim() !== '')
          .onClick(() => { this.submitQuestion() })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .backgroundColor('#FFFFFF')
      .shadow({ radius: 2, color: '#10000000', offsetY: -1 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F8F8')
  }
}
