-- Mark lines as reviewed without touching the files or git.
--
-- Visual-select lines and <leader>rr marks them, <leader>ru unmarks them.
-- Reviewed lines get a coloured line number. The marks are extmarks, so they
-- move with your edits while the buffer is open. They're saved per repository
-- in .git/reviewed.json, never in the work tree, with a hash of each range's
-- text: a range whose text changed while the file wasn't open in nvim loads as
-- stale (red number) and doesn't count as reviewed.
--
-- <leader>rf           marks the whole file
-- :ReviewStatus [rev]  reviewed lines of every file changed since rev
--                      (default HEAD: what isn't committed yet, untracked
--                      files included), so files not opened yet show 0%.
--                      A file that existed at rev only counts its changed
--                      lines; binary files are left out
-- ]r / [r              next / previous line not reviewed

local M = {}

local track = vim.api.nvim_create_namespace('review_track')
local deco = vim.api.nvim_create_namespace('review_deco')

vim.api.nvim_set_hl(0, 'ReviewedNr', { link = 'DiagnosticOk', default = true })
vim.api.nvim_set_hl(0, 'ReviewedStaleNr', { link = 'DiagnosticError', default = true })

-- per buffer: is each tracking extmark stale? { [bufnr] = { [id] = true } }
local stale = {}

local function git_dir(path)
    local dir = vim.fs.dirname(path)
    local out = vim.fn.systemlist({ 'git', '-C', dir, 'rev-parse', '--absolute-git-dir', '--show-toplevel' })
    if vim.v.shell_error ~= 0 or #out < 2 then return nil end
    return out[1], out[2]
end

-- where a buffer's marks live: the store file and the path key in it
local function where(buf)
    local name = vim.api.nvim_buf_get_name(buf)
    if name == '' or vim.bo[buf].buftype ~= '' then return nil end
    local gitdir, root = git_dir(name)
    if not gitdir then return nil end
    return gitdir .. '/reviewed.json', name:sub(#root + 2), root
end

local function read_store(file)
    local ok, lines = pcall(vim.fn.readfile, file)
    if not ok or #lines == 0 then return {} end
    local ok2, data = pcall(vim.json.decode, table.concat(lines, '\n'))
    return ok2 and type(data) == 'table' and data or {}
end

local function write_store(file, data)
    vim.fn.writefile({ vim.json.encode(data) }, file)
end

local function hash(buf, s, e)
    return vim.fn.sha256(table.concat(vim.api.nvim_buf_get_lines(buf, s - 1, e, false), '\n'))
end

-- the buffer's ranges as { s, e, stale } (1-based, inclusive), sorted
local function ranges(buf)
    local out = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, track, 0, -1, { details = true })) do
        local id, row, det = m[1], m[2], m[4]
        local s, e = row + 1, det.end_row
        if det.end_col and det.end_col > 0 then e = e + 1 end
        if e >= s then table.insert(out, { s, e, stale[buf] and stale[buf][id] or false }) end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

local function render(buf)
    vim.api.nvim_buf_clear_namespace(buf, deco, 0, -1)
    for _, r in ipairs(ranges(buf)) do
        local group = r[3] and 'ReviewedStaleNr' or 'ReviewedNr'
        for line = r[1], r[2] do
            vim.api.nvim_buf_set_extmark(buf, deco, line - 1, 0, { number_hl_group = group, strict = false })
        end
    end
end

-- replace the buffer's marks with these ranges ({ s, e, stale })
local function set_ranges(buf, list)
    vim.api.nvim_buf_clear_namespace(buf, track, 0, -1)
    stale[buf] = {}
    local count = vim.api.nvim_buf_line_count(buf)
    for _, r in ipairs(list) do
        local s, e = math.max(1, r[1]), math.min(count, r[2])
        if e >= s then
            local id = vim.api.nvim_buf_set_extmark(buf, track, s - 1, 0, { end_row = e, end_col = 0, strict = false })
            if r[3] then stale[buf][id] = true end
        end
    end
    render(buf)
end

local function save(buf)
    local file, key = where(buf)
    if not file then return end
    local data = read_store(file)
    local list = {}
    for _, r in ipairs(ranges(buf)) do
        -- a stale range keeps its old hash, so it stays stale until re-marked
        local old
        if r[3] then
            for _, o in ipairs(data[key] or {}) do
                if o.s == r[1] and o.e == r[2] then old = o.h end
            end
        end
        table.insert(list, { s = r[1], e = r[2], h = old or hash(buf, r[1], r[2]) })
    end
    data[key] = #list > 0 and list or nil
    write_store(file, data)
end

local function load(buf)
    local file, key = where(buf)
    if not file then return end
    local list = {}
    for _, o in ipairs(read_store(file)[key] or {}) do
        table.insert(list, { o.s, o.e, hash(buf, o.s, o.e) ~= o.h })
    end
    set_ranges(buf, list)
end

-- merged ranges after adding (or, with remove, cutting out) s..e
local function change(buf, s, e, remove)
    local out = {}
    for _, r in ipairs(ranges(buf)) do
        if r[2] < s or r[1] > e then
            table.insert(out, r)
        else
            -- the parts outside s..e stay as they were; s..e itself is cut
            -- out, or (below) re-marked and so no longer stale
            if r[1] < s then table.insert(out, { r[1], s - 1, r[3] }) end
            if r[2] > e then table.insert(out, { e + 1, r[2], r[3] }) end
        end
    end
    if not remove then table.insert(out, { s, e, false }) end
    table.sort(out, function(a, b) return a[1] < b[1] end)

    -- join touching ranges of the same kind
    local merged = {}
    for _, r in ipairs(out) do
        local last = merged[#merged]
        if last and r[1] <= last[2] + 1 and r[3] == last[3] then
            last[2] = math.max(last[2], r[2])
        else
            table.insert(merged, { r[1], r[2], r[3] })
        end
    end
    set_ranges(buf, merged)
    save(buf)
end

local function selection()
    local s, e = vim.fn.line('v'), vim.fn.line('.')
    if s > e then s, e = e, s end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<Esc>', true, false, true), 'n', false)
    return s, e
end

function M.status(rev)
    local buf = vim.api.nvim_get_current_buf()
    if where(buf) then save(buf) end
    local file, _, root = where(buf)
    if not file then
        vim.notify('review: not in a git repository', vim.log.levels.WARN)
        return
    end
    local data = read_store(file)

    local function git(args)
        return vim.fn.systemlist(vim.list_extend({ 'git', '-C', root }, args))
    end

    -- which files to count, and how: 'new' counts the whole file, 'diff'
    -- only the lines changed since rev (a file that existed there only needs
    -- its changes reviewed)
    local kind, binary = {}, {}
    -- default: what isn't committed yet. Committing is how a file leaves the
    -- count, so reviewed files can be committed and stop showing up
    rev = (rev and rev ~= '') and rev or 'HEAD'
    for _, l in ipairs(git({ 'diff', '--name-status', '--diff-filter=AMR', rev })) do
        local status, path = l:match('^(%a)%d*\t.-([^\t]+)$')
        -- a rename is counted whole: its diff is against another path
        if status then kind[path] = status == 'M' and 'diff' or 'new' end
    end
    for _, l in ipairs(git({ 'diff', '--numstat', rev })) do
        local path = l:match('^%-\t%-\t.-([^\t]+)$')
        if path then binary[path] = true end
    end
    for _, p in ipairs(git({ 'ls-files', '--others', '--exclude-standard' })) do kind[p] = 'new' end

    local function is_binary(path)
        local f = io.open(path, 'rb')
        if not f then return false end
        local head = f:read(8000) or ''
        f:close()
        return head:find('\0', 1, true) ~= nil
    end

    -- the new side's line numbers in `git diff -U0 rev -- path`
    local function changed_lines(path)
        local set, n = {}, 0
        for _, l in ipairs(git({ 'diff', '-U0', '--no-color', '--no-ext-diff', rev, '--', path })) do
            local c, d = l:match('^@@ %-%d+,?%d* %+(%d+),?(%d*) @@')
            if c then
                c, d = tonumber(c), d == '' and 1 or tonumber(d)
                for i = c, c + d - 1 do
                    set[i] = true
                    n = n + 1
                end
            end
        end
        return set, n
    end

    local rows, done, all = {}, 0, 0
    for p, k in pairs(kind) do
        local full = root .. '/' .. p
        local ok, lines = pcall(vim.fn.readfile, full)
        if ok and not binary[p] and not is_binary(full) then
            -- the lines marked, minus ranges whose text changed since
            local covered = {}
            for _, o in ipairs(data[p] or {}) do
                local text = table.concat(vim.list_slice(lines, o.s, o.e), '\n')
                if vim.fn.sha256(text) == o.h then
                    for l = o.s, math.min(o.e, #lines) do covered[l] = true end
                end
            end

            local want, total
            if k == 'diff' then
                want, total = changed_lines(p)
            else
                total = #lines
            end
            local n = 0
            for l in pairs(covered) do
                if not want or want[l] then n = n + 1 end
            end
            if total > 0 then
                done, all = done + n, all + total
                table.insert(rows, { p = p, n = n, total = total, k = k })
            end
        end
    end
    table.sort(rows, function(a, b)
        local fa, fb = a.n / a.total, b.n / b.total
        if fa ~= fb then return fa < fb end
        return a.p < b.p
    end)

    local out = {
        ('reviewed %d / %d lines (%d%%)'):format(done, all, all > 0 and math.floor(100 * done / all) or 0),
        ('new: whole file, diff: only the lines changed since %s'):format(rev),
        '',
    }
    for _, r in ipairs(rows) do
        table.insert(out, ('%3d%%  %5d / %-5d  %-4s  %s'):format(
            math.floor(100 * r.n / r.total), r.n, r.total, r.k, r.p))
    end
    vim.cmd('new')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, out)
    vim.cmd('setlocal buftype=nofile bufhidden=wipe noswapfile nomodifiable')
    vim.keymap.set('n', 'q', '<cmd>close<CR>', { buffer = 0 })
    vim.keymap.set('n', '<CR>', function()
        local path = vim.api.nvim_get_current_line():match('%d+%s+/%s+%d+%s+%a+%s+(.+)$')
        if path then vim.cmd('close | edit ' .. vim.fn.fnameescape(root .. '/' .. path)) end
    end, { buffer = 0 })
end

-- next (dir = 1) or previous (dir = -1) line that isn't reviewed
function M.jump(dir)
    local buf = vim.api.nvim_get_current_buf()
    local covered = {}
    for _, r in ipairs(ranges(buf)) do
        if not r[3] then for l = r[1], r[2] do covered[l] = true end end
    end
    local line, last = vim.fn.line('.'), vim.api.nvim_buf_line_count(buf)
    local function inside(l) return l >= 1 and l <= last end
    -- in a gap: go past the rest of it first; then past the reviewed lines
    local l = line
    if not covered[l] then
        while inside(l) and not covered[l] do l = l + dir end
    end
    while inside(l) and covered[l] do l = l + dir end
    if inside(l) then
        vim.api.nvim_win_set_cursor(0, { l, 0 })
    else
        vim.notify('review: nothing unreviewed that way')
    end
end

function M.setup()
    local map = vim.keymap.set
    local cur = vim.api.nvim_get_current_buf
    map('x', '<leader>rr', function()
        local s, e = selection()
        change(cur(), s, e)
    end, { desc = '[R]eview: mark selection [R]eviewed' })
    map('x', '<leader>ru', function()
        local s, e = selection()
        change(cur(), s, e, true)
    end, { desc = '[R]eview: [U]nmark selection' })
    map('n', '<leader>rr', function()
        local l = vim.fn.line('.')
        change(cur(), l, l)
    end, { desc = '[R]eview: mark line [R]eviewed' })
    map('n', '<leader>rf', function()
        local buf = cur()
        change(buf, 1, vim.api.nvim_buf_line_count(buf))
    end, { desc = '[R]eview: mark the whole [F]ile reviewed' })
    map('n', ']r', function() M.jump(1) end, { desc = 'Next unreviewed line' })
    map('n', '[r', function() M.jump(-1) end, { desc = 'Previous unreviewed line' })

    vim.api.nvim_create_user_command('ReviewStatus', function(opts) M.status(opts.args) end,
        { nargs = '?', desc = 'Reviewed lines of every file changed since a rev (default HEAD)' })

    local group = vim.api.nvim_create_augroup('review', { clear = true })
    vim.api.nvim_create_autocmd('BufReadPost', { group = group, callback = function(a) load(a.buf) end })
    vim.api.nvim_create_autocmd('BufWritePost', { group = group, callback = function(a) save(a.buf) end })
    vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI' }, {
        group = group,
        callback = function(a) render(a.buf) end,
    })
    vim.api.nvim_create_autocmd('BufWipeout', { group = group, callback = function(a) stale[a.buf] = nil end })
end

return M
