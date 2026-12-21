
## solution-hint

Hook `UserPromptSubmit` của Claude Code. Khi câu bạn gửi hỏi cách làm hay cách cải thiện, hook chèn một dòng trỏ tới `_vskills-shared/solution-bar.md`, mỗi phiên một lần và nhắc lại sau khi phiên bị nén. Hook chỉ nhắc, không kiểm được câu trả lời. Tắt bằng `VSKILLS_SOLUTION_HINT=off`; kiểm bằng `tools/guards/check-solution-hint`.
