#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# Shell completions generator for opencode-v
# Generates completion scripts for bash, zsh, fish

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/env.sh"
source "$SCRIPT_DIR/logging.sh"

generate_bash_completion() {
    cat << 'EOF'
# opencode-v bash completion
_opencode_v_complete() {
    local cur prev opts
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    opts="--help --version --completions serve debug auth mcp plugin models stats mini run session service reload machine pair upgrade update uninstall"

    case "${prev}" in
        --completions)
            COMPREPLY=( $(compgen -W "bash zsh fish" -- ${cur}) )
            return 0
            ;;
        --log-level)
            COMPREPLY=( $(compgen -W "all trace debug info warn warning error fatal none" -- ${cur}) )
            return 0
            ;;
        --server)
            COMPREPLY=( $(compgen -W "http://127.0.0.1:4096" -- ${cur}) )
            return 0
            ;;
        debug)
            COMPREPLY=( $(compgen -W "agents config heap-dump paths" -- ${cur}) )
            return 0
            ;;
        auth)
            COMPREPLY=( $(compgen -W "list login logout" -- ${cur}) )
            return 0
            ;;
        mcp)
            COMPREPLY=( $(compgen -W "list add remove" -- ${cur}) )
            return 0
            ;;
        plugin)
            COMPREPLY=( $(compgen -W "install list remove" -- ${cur}) )
            return 0
            ;;
        session)
            COMPREPLY=( $(compgen -W "list delete" -- ${cur}) )
            return 0
            ;;
        service)
            COMPREPLY=( $(compgen -W "start restart status stop get" -- ${cur}) )
            return 0
            ;;
        machine)
            COMPREPLY=( $(compgen -W "list add remove" -- ${cur}) )
            return 0
            ;;
        *)
            ;;
    esac

    COMPREPLY=( $(compgen -W "${opts}" -- ${cur}) )
    return 0
}

complete -F _opencode_v_complete opencode
EOF
}

generate_zsh_completion() {
    cat << 'EOF'
# opencode-v zsh completion
#compdef opencode

_opencode_v() {
    local -a commands
    local -a global_opts

    global_opts=(
        '--help[Show help information]'
        '--version[Show version information]'
        '--completions[Print shell completion script]:shell:(bash zsh fish)'
        '--log-level[Sets the minimum log level]:level:(all trace debug info warn warning error fatal none)'
        '--print-logs[Print logs to stderr]'
        '--standalone[Run with a private server]'
        '--server[Connect to a server URL]:url:'
        '--auto[Auto-approve permissions]'
        '--continue[Continue the last session]'
        '--session[Session ID]:session:'
        '--prompt[Prompt to use]:prompt:'
        '--wizard[Start wizard mode]'
    )

    commands=(
        'serve:Start the v2 API and web server'
        'upgrade:Upgrade OpenCode to the latest or a specific version'
        'uninstall:Uninstall OpenCode'
        'acp:Start an Agent Client Protocol server'
        'api:Make a request to the running server'
        'debug:Debugging and troubleshooting tools'
        'auth:Manage integrations and credentials'
        'mcp:Manage MCP (Model Context Protocol) servers'
        'plugin:Manage plugins'
        'models:List all available models'
        'stats:Show shareable usage statistics'
        'mini:Start the minimal interactive interface'
        'run:Run OpenCode with a message'
        'session:Manage sessions'
        'service:Manage the background server'
        'reload:Reload configuration'
        'machine:Manage remote machines'
        'pair:Print one-time links to connect a browser or app'
    )

    if (( CURRENT == 2 )); then
        _describe -t commands 'opencode commands' commands
        _describe -t global_opts 'global options' global_opts
        return
    fi

    case "${words[2]}" in
        --completions)
            _values 'shell' 'bash' 'zsh' 'fish'
            ;;
        --log-level)
            _values 'level' 'all' 'trace' 'debug' 'info' 'warn' 'warning' 'error' 'fatal' 'none'
            ;;
        debug)
            _values 'debug command' 'agents' 'config' 'heap-dump' 'paths'
            ;;
        auth)
            _values 'auth command' 'list' 'login' 'logout'
            ;;
        mcp)
            _values 'mcp command' 'list' 'add' 'remove'
            ;;
        plugin)
            _values 'plugin command' 'install' 'list' 'remove'
            ;;
        session)
            _values 'session command' 'list' 'delete'
            ;;
        service)
            _values 'service command' 'start' 'restart' 'status' 'stop' 'get'
            ;;
        machine)
            _values 'machine command' 'list' 'add' 'remove'
            ;;
        *)
            _describe -t commands 'opencode commands' commands
            _describe -t global_opts 'global options' global_opts
            ;;
    esac
}

_opencode_v "$@"
EOF
}

generate_fish_completion() {
    cat << 'EOF'
# opencode-v fish completion

function __fish_opencode_v_needs_command
    set -l cmd (commandline -opc)
    if test (count $cmd) -eq 1 -o $cmd[1] = "opencode"
        return 0
    end
    return 1
end

complete -c opencode -n "__fish_opencode_v_needs_command" -f -a "serve upgrade uninstall acp api debug auth mcp plugin models stats mini run session service reload machine pair"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l help -d "Show help information"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l version -d "Show version information"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l completions -d "Print shell completion script" -a "bash zsh fish"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l log-level -d "Sets the minimum log level" -a "all trace debug info warn warning error fatal none"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l print-logs -d "Print logs to stderr"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l standalone -d "Run with a private server"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l server -d "Connect to a server URL"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l auto -d "Auto-approve permissions"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l continue -d "Continue the last session"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l session -d "Session ID"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l prompt -d "Prompt to use"
complete -c opencode -n "__fish_opencode_v_needs_command" -f -l wizard -d "Start wizard mode"

# Subcommand completions
complete -c opencode -n "__fish_seen_subcommand_from serve" -f -a "upgrade uninstall acp api debug auth mcp plugin models stats mini run session service reload machine pair"
complete -c opencode -n "__fish_seen_subcommand_from debug" -f -a "agents config heap-dump paths"
complete -c opencode -n "__fish_seen_subcommand_from auth" -f -a "list login logout"
complete -c opencode -n "__fish_seen_subcommand_from mcp" -f -a "list add remove"
complete -c opencode -n "__fish_seen_subcommand_from plugin" -f -a "install list remove"
complete -c opencode -n "__fish_seen_subcommand_from session" -f -a "list delete"
complete -c opencode -n "__fish_seen_subcommand_from service" -f -a "start restart status stop get"
complete -c opencode -n "__fish_seen_subcommand_from machine" -f -a "list add remove"
EOF
}

# Generate completions - call individual generators, NOT main recursively
generate_completions() {
    local shell="${1:-}"
    local output_dir="${2:-$OT_PREFIX/share/bash-completion/completions}"

    case "$shell" in
        bash)
            mkdir -p "$output_dir"
            generate_bash_completion > "$output_dir/opencode"
            log_ok "Bash completion installed to $output_dir/opencode"
            ;;
        zsh)
            mkdir -p "$output_dir"
            generate_zsh_completion > "$output_dir/_opencode"
            log_ok "Zsh completion installed to $output_dir/_opencode"
            ;;
        fish)
            mkdir -p "$output_dir"
            generate_fish_completion > "$output_dir/opencode.fish"
            log_ok "Fish completion installed to $output_dir/opencode.fish"
            ;;
        all)
            generate_completions bash "$output_dir"
            generate_completions zsh "$output_dir"
            generate_completions fish "$output_dir"
            ;;
        *)
            log_err "Unknown shell: $shell. Use: bash, zsh, fish, or all"
            return 1
            ;;
    esac
    return 0
}

# If run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    source "$(dirname "${BASH_SOURCE[0]}")/env.sh"
    source "$(dirname "${BASH_SOURCE[0]}")/logging.sh"
    generate_completions "$@"
fi