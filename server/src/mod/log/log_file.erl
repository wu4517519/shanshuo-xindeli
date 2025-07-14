%%----------------------------------------------------
%% 文件日志，不入库，保存N天日志信息 提供技术查看定位问题
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_file).
-behaviour(gen_server).
-export([
        log/5
        ,do_log/4
    ]).
-export([info/2, cast/2, call/2, start_num/0, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {zone = 1, file, file_name, rows = 0, all_rows = 0, time}).
-include("common.hrl").
-include("timer.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("attr.hrl").
-define(PATH, "./log_file").            %% 日志文件存储位置
-define(TIME_LOG_FILE, 1800 * 1000).    %% 产生新日志文件的时间周期
-define(LOG_FILE_NUM, 20).              %% 进程数量
-define(LOG_SAVE_DAYS, 10).             %% 只保留N天日志 一般问题都是几天内会收到反馈 不需要保存太久
-ifdef(debug).
-define(LOG_FILE_MIN_LEV, 1).          %% 最小等级要求
-else.
-define(LOG_FILE_MIN_LEV, 10).          %% 最小等级要求
-endif.
-define(LOG_FILE_RESET_TIME, 60000).    %% 定时重置时间

%% @doc 日志处理
log(Mod, Code, Data, Line, Role) ->
    case log_cfg(Mod, Code, Data) of 
        {ok, Title, Msg} -> 
            do_log(Title, Msg, Line, Role);
        _ ->
            ok 
    end.
do_log(Title, Msg, Line, #role{id = {Rid, SrvId}, name = Name, lev = Lev, assets = #assets{gold = Gold, coin = Coin}}) when Lev >= ?LOG_FILE_MIN_LEV ->
    Log = util:fbin("[line:~w][name:~ts][id:~w,~ts][lev:~w][gold:~w][coin:~w]~ts,~ts==>~w~n", [Line, Name, Rid, SrvId, Lev, Gold, Coin, Title, Msg, get(role_gain_log_items)]),
    info(Rid, {write, Log}),
    ok;
do_log(_Title, _Msg, _Line, _Role) ->
    ok.

%% 日志监听配置
log_cfg(async, 0, {Mod = combat_end, Fun, _Args}) -> 
    case get(role_gain_log_items) of 
        [_ | _] -> {ok, "角色异步调用", util:flist("mod:~w, fun:~w", [Mod, Fun])};
        _ -> skip 
    end;
log_cfg(sync, 0, {Mod = combat_end, Fun, _Args}) -> 
    case get(role_gain_log_items) of 
        [_ | _] -> {ok, "角色同步调用", util:flist("mod:~w, fun:~w", [Mod, Fun])};
        _ -> skip 
    end;
log_cfg(async, 0, {Fun, _Args}) -> {ok, "角色异步调用", util:flist("mod:~w, fun:~w", [util:fun_form_mod(Fun), Fun])};
log_cfg(async, 0, {undefined, Fun, _Args}) -> {ok, "角色异步调用", util:flist("mod:~w, fun:~w", [util:fun_form_mod(Fun), Fun])};
log_cfg(async, 0, {Mod, Fun, _Args}) -> {ok, "角色异步调用", util:flist("mod:~w, fun:~w", [Mod, Fun])};
log_cfg(sync, 0, {Fun, _Args}) -> {ok, "角色同步调用", util:flist("mod:~w, fun:~w", [util:fun_form_mod(Fun), Fun])};
log_cfg(sync, 0, {undefined, Fun, _Args}) -> {ok, "角色同步调用", util:flist("mod:~w, fun:~w", [util:fun_form_mod(Fun), Fun])};
log_cfg(sync, 0, {Mod, Fun, _Args}) -> {ok, "角色同步调用", util:flist("mod:~w, fun:~w", [Mod, Fun])};
log_cfg(loop_timer, 0, {undefined, Fun, _Args}) -> {ok, "角色定时器调用", util:flist("mod:~w, fun:~w", [util:fun_form_mod(Fun), Fun])};
log_cfg(loop_timer, 0, {Mod, Fun, _Args}) -> {ok, "角色定时器调用", util:flist("mod:~w, fun:~w", [Mod, Fun])};
log_cfg(timer, 0, {#timer{id = Id, m = undefined, f = Fun}}) -> {ok, "角色定时调用", util:flist("id:~w, mod:~w, fun:~w", [Id, util:fun_form_mod(Fun), Fun])};
log_cfg(timer, 0, {#timer{id = Id, m = Mod, f = Fun}}) -> {ok, "角色定时调用", util:flist("id:~w, mod:~w, fun:~w", [Id, Mod, Fun])};
log_cfg(_Mod, Code, Data) when is_integer(Code) andalso Code >= 1000 -> %% 只处理协议请求
    case rpc_cfg:log_title(Code, Data) of 
        S = [_ | _] -> {ok, S, util:flist("请求信息:~w,~w", [Code, rpc_cfg:log_data(Code, Data)])};
        _ -> {ok, util:flist("未知协议_~w", [Code]), util:flist("请求信息:~w,~w", [Code, rpc_cfg:log_data(Code, Data)])}
    end;
log_cfg(_Mod, _Code, _Data) -> %% 异步处理、同步处理、定时处理过滤
    false.

%% @doc IFNO信息请求
info(N, Info) -> get_proc(N) ! Info.

%% @doc CAST信息请求
cast(N, Info) -> gen_server:cast(get_proc(N), Info).

%% @doc CALL同步调用
call(N, Info) ->
    ?CALL(get_proc(N), Info).

%% @doc 获取进程
get_proc(1) -> log_file_1;
get_proc(2) -> log_file_2;
get_proc(3) -> log_file_3;
get_proc(4) -> log_file_4;
get_proc(5) -> log_file_5;
get_proc(6) -> log_file_6;
get_proc(7) -> log_file_7;
get_proc(8) -> log_file_8;
get_proc(9) -> log_file_9;
get_proc(10) -> log_file_10;
get_proc(11) -> log_file_11;
get_proc(12) -> log_file_12;
get_proc(13) -> log_file_13;
get_proc(14) -> log_file_14;
get_proc(15) -> log_file_15;
get_proc(16) -> log_file_16;
get_proc(17) -> log_file_17;
get_proc(18) -> log_file_18;
get_proc(19) -> log_file_19;
get_proc(20) -> log_file_20;
get_proc(N) when is_integer(N) -> get_proc(N rem ?LOG_FILE_NUM + 1);
get_proc(N) -> N.

%% 启动多个
start_num() -> start_num(?LOG_FILE_NUM).
start_num(0) -> ok;
start_num(N) ->
    start_link(N),
    start_num(N - 1).

start_link(N) ->
    gen_server:start_link({local, get_proc(N)}, ?MODULE, [N], []).

init([N]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    FullName = lists:concat([?PATH, "/log_", N, ".txt"]),
    {ok, F} = file:open(FullName, [append, raw, {delayed_write, 16 * 1024, 2}]),
    State = #state{file = F, file_name = FullName, zone = N},
    erlang:send_after(util:rand(1000000, 1200000), self(), loop), %% 错开时间 
    erlang:send_after(date:next_diff(4, 0, 0) * 1000 + util:rand(1, 300000), self(), del_file),
    erlang:send_after(?LOG_FILE_RESET_TIME + N * 30, self(), reset_time),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(new_file, State) ->
    {noreply, new_file(State)};

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 写文件操作
handle_info({write, Content} , State = #state{file = F, rows = Rows, all_rows = AllRows, time = undefined}) ->
    case sys_env:get(log_txt_file) of 
        false -> {noreply, State};
        _ ->
            {{Y, M, D}, {H, I, S}} = erlang:localtime(), %% 大量调用可能会有性能问题 所以设置成1分钟一次
            Time = util:fbin("~w/~s/~s ~s:~s:~s=>", [Y, i2s(M), i2s(D), i2s(H), i2s(I), i2s(S)]),
            case file:write(F, <<Time/binary, Content/binary>>) of
                ok -> {noreply, State#state{rows = Rows + 1, all_rows = AllRows + 1, time = Time}};
                Err ->
                    ?ERR("写日志操作失败: ~w", [Err]),
                    {noreply, State#state{time = Time}}
            end 
    end;
handle_info({write, Content} , State = #state{file = F, rows = Rows, all_rows = AllRows, time = Time}) ->
    case sys_env:get(log_txt_file) of 
        false -> {noreply, State};
        _ ->
            case file:write(F, <<Time/binary, Content/binary>>) of
                ok -> {noreply, State#state{rows = Rows + 1, all_rows = AllRows + 1}};
                Err ->
                    ?ERR("写日志操作失败: ~w", [Err]),
                    {noreply, State}
            end 
    end;

%% 定时重置时间
handle_info(reset_time, State) ->
    erlang:send_after(?LOG_FILE_RESET_TIME, self(), reset_time),
    {noreply, State#state{time = undefined}};

%% 定时保存日志
handle_info(loop, State) ->
    erlang:send_after(?TIME_LOG_FILE, self(), loop),
    {noreply, new_file(State)};

%% 每天5点删除日志处理 
handle_info(del_file, State = #state{zone = 1}) ->
    Now = date:unixtime(),
    del_day_file(Now, ?LOG_SAVE_DAYS),
    del_day_file(Now, ?LOG_SAVE_DAYS + 1),
    erlang:send_after(date:next_diff(4, 0, 0) * 1000 + util:rand(1, 300000), self(), del_file),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State = #state{file = F}) ->
    ?INFO("开始关闭", []),
    file:close(F),
    ?INFO("关闭完成", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 归档当前日志并创建一个新文件继续记录日志
new_file(State = #state{rows = 0}) -> State; %% 当前文件没有写入任何信息
new_file(State = #state{file = F, file_name = FullName, zone = N}) ->
    case F of
        undefined -> ignore;
        _ -> file:close(F)
    end,
    {{Y, M, D}, {H, I, S}} = erlang:localtime(),
    TargetDir = lists:concat([?PATH, "/", Y * 10000 + M * 100 + D]),
    TargetFile = lists:concat([TargetDir, "/", "log_", N, "_", i2s(H), "-", i2s(I), "-", i2s(S), ".txt"]),
    make_dir(TargetDir),
    Cmd = lists:concat(["mv ", FullName, " ", TargetFile]),
    os:cmd(Cmd),
    {ok, Nf} = file:open(FullName, [append, raw, {delayed_write, 16 * 1024, 2}]), %% 用append的原因是为了防止mv失败时造成日志丢失
    State#state{file = Nf, rows = 0}.
i2s(0) -> "00";
i2s(1) -> "01";
i2s(2) -> "02";
i2s(3) -> "03";
i2s(4) -> "04";
i2s(5) -> "05";
i2s(6) -> "06";
i2s(7) -> "07";
i2s(8) -> "08";
i2s(9) -> "09";
i2s(N) -> integer_to_list(N).

%% 建立指定目录
make_dir(Dir) ->
    case filelib:is_dir(Dir) of
        false -> file:make_dir(Dir);
        _ -> skip
    end.

%% 删除一天文件
del_day_file(Now, Days) ->
    Time = Now - Days * 86400,
    {{Y, M, D}, _} = date:seconds_to_datetime(Time),
    TargetDir = lists:concat([?PATH, "/", Y * 10000 + M * 100 + D]),
    Cmd = lists:concat(["rm -rf ", TargetDir]),
    ?INFO("删除日志文件:~ts", [TargetDir]),
    os:cmd(Cmd).
