# ClipHarbor 工作约定

称呼用户为锴哥。

## 本项目例外

ClipHarbor 参照 Mac Window Switcher，在当前 Mac 的 /Users/renqiukai/env/clipharbor 开发、测试、构建、执行 Git 和本地升级。仅限本项目。开始前检查主机、目录、分支、工作区和运行实例，保留已有改动。

## 本地升级

1. 新版本在 scripts/upgrade.sh 更新 version 和 build。使用 ./run.sh（等同 bash scripts/upgrade.sh）执行测试、构建、签名、备份、正常退出、原位替换和检查。禁止直接启动 .build 副本或强制结束进程。
2. 固定安装位置 ~/Applications/ClipHarbor.app、标识 com.clipharbor.app、钥匙串 ClipHarbor.keychain-db、身份 ClipHarbor Local Release 和指纹 C657A8954A2144284082FAF18C45E5178B55436F。仅无版本号的旧安装及其备份允许旧指纹 9D64AA962C904CCD4A3CFAF8C74DF837AC0F450A。不得自动换证、退回临时签名或将私钥和密码提交仓库。
3. 签名失败保留当前版本。应用退出时会保存剪贴板历史并清理导出任务，退出超时需查看提示。替换失败检查回滚结果。不得重置 TCC 或删除辅助功能条目。
4. 发布后用 ./run.sh --check 复查版本、签名、当前 PID、辅助功能、快捷键注册和登录项。pending 需要用户在系统设置授权，授权后复查。快捷键注册和实际粘贴分开验收。不要读取或输出用户剪贴板内容。
