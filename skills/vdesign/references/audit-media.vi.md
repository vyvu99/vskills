# Audit: ảnh, minh họa, video

- [ ] Component ảnh có kích thước của project trong khung có cỡ hoặc tỉ lệ rõ, để không nhảy layout?
- [ ] `object-contain` tràn viền: tỉ lệ khung khớp ảnh đã đo? Cắt nhẹ được thì `object-cover` với mép mờ?
- [ ] Chủ thể vẫn thấy trong khung cắt trên di động; bố cục khác nhau thì dùng nguồn của `<picture>`?
- [ ] Minh họa đè lên chữ được định vị tuyệt đối và chừa chỗ cho chữ? (`float` + `shape-outside` không tác dụng trong flex hay grid.)
- [ ] Minh họa trên cùng một hàng neo cùng một cạnh với `object-position` khớp nhau?
- [ ] Lớp phủ trang trí có `z-index` rõ, để phần tử định vị đứng sau không đè lên?
- [ ] Minh họa qua được cổng chống rập khuôn trong `SKILL.md`?
- [ ] Video hero: `muted autoplay loop playsinline` kèm poster, di động dùng ảnh tĩnh?
