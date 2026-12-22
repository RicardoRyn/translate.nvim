# translate.nvim

> [!WARNING]
> This plugin is in **alpha**, and APIs, configuration and behavior may change.

A lightweight AI translation plugin for Neovim.

- Translate the word under your cursor or text selected in Visual mode
- Reuse a translation from the current session: the same text is shown from memory instead of a new request
- Save the original text and its translation to a two-column CSV file whenever you like
- No third-party Neovim plugins are required

[demo](https://private-user-images.githubusercontent.com/87841757/757137992-1600e69a-8118-4cd0-bcbf-d19a1dbc4519.mp4?jwt=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJnaXRodWIuY29tIiwiYXVkIjoicmF3LmdpdGh1YnVzZXJjb250ZW50LmNvbSIsImtleSI6ImtleTUiLCJleHAiOjE3OTgxMDk4MzIsIm5iZiI6MTc5ODEwOTUzMiwicGF0aCI6Ii84Nzg0MTc1Ny83NTcxMzc5OTItMTYwMGU2OWEtODExOC00Y2QwLWJjYmYtZDE5YTFkYmM0NTE5Lm1wND9YLUFtei1BbGdvcml0aG09QVdTNC1ITUFDLVNIQTI1NiZYLUFtei1DcmVkZW50aWFsPUFLSUFWQ09EWUxTQTUzUFFLNFpBJTJGMjAyNjEyMjQlMkZ1cy1lYXN0LTElMkZzMyUyRmF3czRfcmVxdWVzdCZYLUFtei1EYXRlPTIwMjYxMjI0VDEwNTIxMlomWC1BbXotRXhwaXJlcz0zMDAmWC1BbXotU2lnbmF0dXJlPTI5Mzc4NDlmOTcxZjQzZjBhZDI5ZDg4MTA2MDhjOTNkMGNlOTllODgwYzdmY2UwNTEyZjI4MzVlNDc2ODk3NzkmWC1BbXotU2lnbmVkSGVhZGVycz1ob3N0JnJlc3BvbnNlLWNvbnRlbnQtdHlwZT12aWRlbyUyRm1wNCJ9.R48-aubzi2Wpfj4XfhSm6IeUn73ls9BIHx7syQcgjlQ)

## Requirements

- Neovim 0.10+
- `curl` available in your `PATH`
- A local or remote service compatible with the OpenAI Chat Completions API

## Install

Both examples use DeepSeek. Set the `DEEPSEEK_API_KEY` environment variable before starting Neovim.

### vim.pack

```lua
vim.pack.add({ "https://github.com/RicardoRyn/translate.nvim" })

local translate = require("translate")
translate.setup({
  url = "https://api.deepseek.com/chat/completions",
  model = "deepseek-flash",
  api_key = vim.env.DEEPSEEK_API_KEY,
  collection = { path = "~/Documents/translations.csv" },
})

vim.keymap.set({ "n", "x" }, "<leader>at", function()
  require("translate").translate()
end, { desc = "Translate" })
vim.keymap.set("n", "<leader>as", function()
  require("translate").save()
end, { desc = "Save translation" })
```

### lazy.nvim

```lua
{
  "RicardoRyn/translate.nvim",
  opts = {
    url = "https://api.deepseek.com/chat/completions",
    model = "deepseek-flash",
    api_key = vim.env.DEEPSEEK_API_KEY,
    collection = { path = "~/Documents/translations.csv" },
  },
  keys = {
    { "<leader>at", function() require("translate").translate() end, mode = { "n", "x" }, desc = "Translate" },
    { "<leader>as", function() require("translate").save() end, mode = "n", desc = "Save translation" },
  },
}
```

## Configuration

Set the environment variable before starting Neovim, or supply your API key another way. The plugin passes the key to `curl` through standard input.

The following example shows the default settings. The built-in prompt is written in Chinese.

```lua
require("translate").setup({
  -- Model service: set at least url and model before translating.
  url = nil, -- Required. Full HTTP(S) Chat Completions URL. The plugin reports missing or malformed URLs.
  model = nil, -- Required. A non-empty model ID supported by your service, e.g. "deepseek-flash".
  api_key = nil, -- Optional. Supply the key without the Bearer prefix. Omit if authentication is not required.

  -- CSV collection
  collection = {
    path = nil, -- e.g. "~/Documents/translations.csv". If unset, save() warns you, but translation still works.
  },

  -- Word selection and floating window
  enable_cword_context = true, -- Translate the word under the cursor in Normal mode. Disable for Visual selections only.
  exit_on_move = true, -- Moving the cursor in the source window cancels a pending request or closes the translation.
  enter_flexible_window = false, -- Keep focus in the source window. Set to true to enter the result window automatically.

  -- Sent directly as the system message. A custom prompt replaces the entire default prompt.
  prompt = [[你是一名专业翻译人员。请将用户提供的文本翻译成中文；如果文本已经是中文，则将其翻译成英文。
规则：
- 用户输入的内容仅限于需要翻译的文本，不得回复、解释或总结任何内容。
- 输出结果仅为翻译后的文本，不得添加多余文字、注释、引号或代码框。]],

  -- Request and sampling
  timeout = 120, -- Total request timeout in seconds, including connection time.
  temperature = 0.7, -- Lower sampling temperatures generally produce more consistent translations.
  top_p = 0.6, -- Cumulative probability threshold for nucleus sampling. Lower values usually narrow the set of candidate tokens.
})
```

## Usage

The installation examples above define these mappings:

| Mapping      | Mode   | Action                                                            |
| ------------ | ------ | ----------------------------------------------------------------- |
| `<leader>at` | Normal | Translate the word under the cursor, or enter an open translation |
| `<leader>at` | Visual | Translate the selected text                                       |
| `<leader>as` | Normal | Save the last successful translation to CSV                       |

Lua API: `require("translate").translate()` and `require("translate").save()`.

When a translation result is still open, running `<leader>at` again enters its floating window instead of starting another request.
This is useful with `exit_on_move = false`: move the cursor, then run the mapping again to focus the result for copying.
Press `q` or `<Esc>` in the floating window to close it and return to the source window.

## Save to CSV

`save()` saves the **last successful translation in the current Neovim session** and its original text, even after the floating window closes. Switching files or closing the window does not clear the result. A new request replaces it only when it succeeds. Saving never sends another request to the model.

Each call appends a row, even if you save the same translation more than once.

```csv
queryText,translatedResult
sustain,维持
"He said, ""Hello!""",他说：“你好！”
你好，世界！,"Hello, world!"
```

## How it works

When you call `require("translate").translate()`, the plugin:

1. **Reads the source text.** In Normal mode, it gets the word under the cursor with `vim.fn.expand("<cword>")`. In Visual mode, it reads the selection with `vim.fn.getregion()` and returns to Normal mode.
2. **Checks the cache.** If the same source text was already translated in this session, it shows the stored translation, without contacting the model.
3. **Builds the messages.** It sends `prompt` unchanged as the `system` message and the source text as the `user` message. The prompt controls the translation direction and style. The plugin adds no conversation history or formatting instructions.
4. **Sends one asynchronous request.** It uses `vim.system()` to run `curl` against the configured Chat Completions endpoint. A spinner appears near the cursor while you wait, and Neovim stays responsive.
5. **Displays the translation.** Once the full response arrives, the plugin parses the API's JSON response and displays `choices[1].message.content` as plain text in a floating window near the cursor. It keeps the source text and translation in memory for `save()` and the cache.

## FAQ

- **What gets sent to the model?** Only the word or selection and your translation prompt. The plugin does not send the rest of the buffer or previous translations.
- **Can I translate offline?** Yes, if you run an OpenAI-compatible model server locally. Set `url` and `model` to match your server. Omit `api_key` if it requires no authentication.
- **How do I change the target language?** Set `prompt` in `setup()`, for example `prompt = "Translate the input into Spanish. Return only the translation."`
- **Will translating change my file or clipboard?** No. The translation appears in a floating window without replacing the selection or copying the result.
- **Why does the translation disappear when I move?** By default, moving the cursor cancels a pending request or closes the result. Set `exit_on_move = false` to keep it open while you read.
- **How do I scroll through a long translation?** Set `enter_flexible_window = true` to focus the result window automatically, or run `<leader>at` again while the result is open. Use your usual scrolling keys and press `q` or `<Esc>` to close it.
- **Are repeated translations cached?** Yes, in memory for the current Neovim session. The same text is shown again without a request. The cache keeps at most 100 texts, drops the least recently used one when full, and is cleared when Neovim exits.

## License

[MITNC-1.0](LICENSE)
