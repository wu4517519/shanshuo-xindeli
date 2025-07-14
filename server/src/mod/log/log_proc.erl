%%----------------------------------------------------
%% 日志处理进程
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(log_proc).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/2
    ]
).
-include("common.hrl").
-include("role.hrl").

-define(PATH, "./log"). %% 日志文件存储位置
-define(TIME_LOG_FILE, 1200000). %% 产生新日志文件的时间周期
-define(LOG_BUFFER_MAX_NUM, 50).
-define(LOG_SAVE_DAYS, 6).             %% 只保留N天日志 一般问题都是几天内会收到反馈 不需要保存太久

-define(LOG_DETS_NUM, 10).             %% 总共dets数量
-define(LOG_DETS_FILE_NUM, 500000).    %% 每个dets最大存放日志量

-record(state, {
        file
        ,flume_client
        ,dets 
        ,dets_num = ?LOG_DETS_NUM
        ,file_name
        ,idx = 0    %% 当前文件日志编号
        ,acc_idx = 0 %% 累计编号
        ,buffer = []
        ,json_encode_fun
    }
).

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% @doc 服务启动
-spec start_link(FileName::string(), Flag::boolean()) -> ignore | {ok, pid()} | {error, any()}.
start_link(FileName, Flag) ->
    gen_server:start_link(?MODULE, [FileName, Flag], []).

%%----------------------------------------------------
%% 内部处理
%%----------------------------------------------------

init([FileName, Flag]) ->
    process_flag(trap_exit, true),
    Atom = list_to_atom(lists:concat(["log_proc_", FileName])), 
    FullName = ?PATH ++ "/" ++ FileName ++ ".txt",
    {ok, F} = file:open(FullName, [append, raw, {delayed_write, 16 * 1024, 2}]),
    EncodeFun = json:encoder([{utf8, true}]),
    State = open_dets(#state{file = F, dets = Atom, file_name = FileName, json_encode_fun = EncodeFun}),
    erlang:send_after(util:rand(800000, 820000), self(), loop), %% 错开时间 
    FlumeRef = erlang:send_after(util:rand(30000, 100000), self(), flume_submit), %% 错开时间 
    erlang:put(flume_ref, FlumeRef),
    erlang:register(Atom, self()), %% 注册一个名字，方便查看信息
    put(file_name, FileName),
    self() ! init,
    case Flag of 
        true -> erlang:send_after(date:next_diff(4, 10, 0) * 1000 + util:rand(1, 300000), self(), del_file);
        _ -> skip 
    end,
    ets:insert(log_pids, {Atom, self()}), 
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(new_file , State) ->
    {noreply, new_file(State)};

handle_cast(_Msg, State) ->
    {noreply, State}.

%% flume提交
handle_info({write, Id, Content = #{}} , State = #state{flume_client = C0, idx = Idx, buffer = Buffer, file = F, acc_idx = AccIdx, json_encode_fun = EncodeFun}) ->
    %% 自定义内容先统一转成字符串
    Content1 = case Content of
        #{"header_type" := <<"custom-event">>, "comments" := Comments} ->
            Content#{"comments" := unicode:characters_to_binary(json:encode(Comments))};
        _ -> Content
    end,
    Content2 = Content1#{"log_id" => Id},
    case write_file_log(F, EncodeFun, Content2) of
        true ->
            NewBuffer = [Content2 | Buffer],
            State1 = State#state{acc_idx = AccIdx + 1},
            case Idx + 1 >= ?LOG_BUFFER_MAX_NUM of
                true when C0 =/= undefined ->
                    case catch flume_ret(log_flume:submit(C0, NewBuffer)) of
                        {C0, {ok, 0}} ->
                            C1 = next_flume(C0),
                            {noreply, State1#state{idx = 0, buffer = [], flume_client = C1}};
                        {error, closed} ->
                            case catch log_flume:submit(NewBuffer) of
                                {C1, {ok, 0}} ->
                                    C2 = next_flume(C1),
                                    {noreply, State1#state{flume_client = C2, buffer = [], idx = 0}};
                                _Else ->
                                    ?ERR("flume 提交失败 ~w", [_Else]),
                                    NewState = buffer_to_dets(NewBuffer, State1#state{buffer = [], idx = 0}),
                                    {noreply, NewState}
                            end;
                        _Else ->
                            ?ERR("flume 提交失败 ~w", [_Else]),
                            NewState = buffer_to_dets(NewBuffer, State1#state{buffer = [], idx = 0}),
                            {noreply, NewState}
                    end;
                true ->
                    case catch log_flume:submit(NewBuffer) of
                        {C1, {ok, 0}} ->
                            C2 = next_flume(C1),
                            {noreply, State1#state{flume_client = C2, buffer = [], idx = 0}};
                        _Else ->
                            ?ERR("flume 提交失败 ~w", [_Else]),
                            NewState = buffer_to_dets(NewBuffer, State1#state{buffer = [], idx = 0}),
                            {noreply, NewState}
                    end;
                _ ->
                    {noreply, State1#state{idx = Idx + 1, buffer = NewBuffer}}
            end;
        _Err ->
            {noreply, State}
    end;

%% 写文件操作
handle_info({write, Id, Content} , State = #state{file = F, acc_idx = AccIdx}) ->
    case catch file:write(F, unicode:characters_to_binary(io_lib:format("~w$$~ts~n", [Id, Content]))) of
        ok -> {noreply, State#state{acc_idx = AccIdx + 1}};
        Err ->
            ?ERR("写日志操作失败: ~w", [Err]),
            {noreply, State}
    end;

%% 定时保存日志
handle_info(loop, State) ->
    erlang:send_after(?TIME_LOG_FILE, self(), loop),
    {noreply, new_file(State)};

%% 定时提交日志
handle_info(flume_submit , State = #state{flume_client = C0, dets = Dets, buffer = Buffer}) ->
    case time() of 
        %%　{0, _, _} -> sys_env:set(log_txt_file, false);
        _ -> sys_env:set(log_txt_file, true)
    end,
    State1 = case Buffer of
        [_ | _] when C0 =/= undefined ->
            case flume_ret(log_flume:submit(C0, Buffer)) of
                {_, {ok, 0}} ->
                    C1 = submit_dets(C0, Dets),
                    C2 = next_flume(C1),
                    State#state{idx = 0, flume_client = C2, buffer = []};
                {error, closed} ->
                    case log_flume:submit(Buffer) of
                        {C1, {ok, 0}} ->
                            C2 = submit_dets(C1, Dets),
                            C3 = next_flume(C2),
                            State#state{flume_client = C3, buffer = [], idx = 0};
                        _Else ->
                            ?ERR("flume 提交失败 ~w", [_Else]),
                            buffer_to_dets(Buffer, State#state{buffer = [], idx = 0})
                    end;
                _Else ->
                    ?ERR("flume 提交失败 ~w", [_Else]),
                    buffer_to_dets(Buffer, State#state{buffer = [], idx = 0})
            end;
        [_ | _] ->
            case log_flume:submit(Buffer) of
                {C1, {ok, 0}} ->
                    C2 = submit_dets(C1, Dets),
                    C3 = next_flume(C2),
                    State#state{flume_client = C3, buffer = [], idx = 0};
                _Else ->
                    ?ERR("flume 提交失败 ~w", [_Else]),
                    buffer_to_dets(Buffer, State#state{buffer = [], idx = 0})
            end;
        _ ->
            C1 = submit_dets(C0, Dets),
            C2 = next_flume(C1),
            State#state{flume_client = C2}
    end,
    case erlang:get(flume_ref) of
        OldRef when is_reference(OldRef) ->
            erlang:cancel_timer(OldRef);
        _ -> ok
    end,
    NewState = check_dets_empty(State1),
    FlumeRef =
    case get(chat) of 
        true -> erlang:send_after(util:rand(10000, 15000), self(), flume_submit); %% 错开时间 
        _ -> erlang:send_after(util:rand(90000, 180000), self(), flume_submit) %% 错开时间 
    end,
    erlang:put(flume_ref, FlumeRef),
    case NewState of
        #state{} ->
            {noreply, NewState};
        _Unkown ->
            ?ERR("未知结构 ~w", [_Unkown]),
            {noreply, State}
    end;

%% 初始化链接
handle_info(init, State) ->
    ?INFO("flume 服务器初始化: ~s", [get(file_name)]),
    case log_flume:init() of
        {ok, C0} -> 
            ?INFO("flume 服务器初始化完成: ~s", [get(file_name)]),
            C1 = next_flume(C0),
            {noreply, State#state{flume_client = C1}};
        _Else ->
            ?ERR("flume 服务器连接失败 ~s ~w", [get(file_name), _Else]),
            {noreply, State}
    end;

%% 删除目录
handle_info(del_file, State) ->
    Now = date:unixtime(),
    del_day_file(Now, ?LOG_SAVE_DAYS),
    del_day_file(Now, ?LOG_SAVE_DAYS + 1),
    del_day_file(Now, ?LOG_SAVE_DAYS + 2),
    del_day_file(Now, ?LOG_SAVE_DAYS + 3),
    del_day_file(Now, ?LOG_SAVE_DAYS + 4),
    del_day_file(Now, ?LOG_SAVE_DAYS + 5),
    erlang:send_after(date:next_diff(4, 10, 0) * 1000 + util:rand(1, 300000), self(), del_file),
    {noreply, State};

handle_info(print, State = #state{file_name = FileName, buffer = Buffer}) ->
    ?INFO("~s===>~w", [FileName, length(Buffer)]),
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("接收到非法信息:~w", [_Info]),
    {noreply, State}.

terminate(_Reason, State = #state{file = F, buffer = Buffer, dets = Dets, flume_client = C0}) ->
    file:close(F),
    buffer_to_dets(Buffer, State),
    dets:close(Dets),
    log_flume:close(C0),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% 归档当前日志并创建一个新文件继续记录日志
new_file(State = #state{acc_idx = 0}) -> State; %% 当前文件没有写入任何信息
new_file(State = #state{file = F, file_name = FileName}) ->
    case F of
        undefined -> ignore;
        _ -> file:close(F)
    end,
    FullName = ?PATH ++ "/" ++ FileName ++ ".txt",
    {{Y, M, D}, {H, I, S}} = calendar:now_to_local_time(date:now()),
    TargetDir = target_dir(Y, M, D),
    make_dir(TargetDir),
    TargetFile = lists:concat([TargetDir, "/", FileName, "_", Y, "-", M, "-", D, "-", H, "-", I, "-", S, ".txt"]),
    Cmd = lists:concat(["mv ", FullName, " ", TargetFile]),
    os:cmd(Cmd),
    {ok, Nf} = file:open(FullName, [append, raw, {delayed_write, 16 * 1024, 2}]), %% 用append的原因是为了防止mv失败时造成日志丢失
    State#state{file = Nf, acc_idx = 0}.

%% 获取目录 
target_dir(Y, M, D) ->
    lists:concat([?PATH, "/", Y * 10000 + M * 100 + D]).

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
    TargetDir = target_dir(Y, M, D),
    Cmd = lists:concat(["rm -rf ", TargetDir]),
    ?INFO("删除日志文件:~ts", [TargetDir]),
    os:cmd(Cmd).

buffer_to_dets([], State) ->
    State;
buffer_to_dets(L, State = #state{dets = Dets, dets_num = DetsNum, file_name = FileName}) ->
    case [{I, Log} || Log = #{"log_id" := I, "header_type" := Type} <- L, Type =/= <<"chat">>] of 
        [] -> 
            State;
        Logs ->
            case dets:info(Dets, size) of 
                Size when Size >= ?LOG_DETS_FILE_NUM andalso DetsNum >= ?LOG_DETS_NUM -> %% 超出本地存档限制 日志丢弃处理
                    ?INFO("~w 日志超出限制,丢弃处理:~w", [Dets, length(Logs)]),
                    State;
                Size when Size >= ?LOG_DETS_FILE_NUM ->
                    case catch dets:close(Dets) of 
                        ok ->
                            DetsFile = "./dets/" ++ FileName ++ "_" ++ integer_to_list(DetsNum + 1) ++ ".dets",
                            dets:open_file(Dets, [{file, DetsFile}, {keypos, 1}, {type, set}]),
                            dets:insert(Dets, Logs),
                            ?INFO("~w dets已满 启动新dets: ~w", [Dets, DetsNum + 1]),
                            State#state{dets_num = DetsNum + 1};
                        Err ->
                            catch dets:insert(Dets, Logs),
                            ?ERR("~w 关闭dets失败:~w, ~w", [Dets, DetsNum, Err]),
                            State 
                    end;
                _ ->
                    dets:insert(Dets, Logs),
                    State 
            end 
    end.

%% 启动一个日志dets
open_dets(State = #state{file_name = FileName, dets_num = 0, dets = Atom}) ->
    dets:open_file(Atom, [{file, "./dets/" ++ FileName ++ ".dets"}, {keypos, 1}, {type, set}]),
    State;
open_dets(State = #state{file_name = FileName, dets_num = DetsNum, dets = Atom}) ->
    DetsFile = "./dets/" ++ FileName ++ "_" ++ integer_to_list(DetsNum) ++ ".dets",
    dets:open_file(Atom, [{file, DetsFile}, {keypos, 1}, {type, set}]),
    check_dets_empty(State).

%% 判断dets是否空了
check_dets_empty(State = #state{dets_num = DetsNum, dets = Atom, file_name = FileName}) when DetsNum > 0 ->
    case dets:info(Atom, size) of 
        0 ->
            case catch dets:close(Atom) of 
                ok ->
                    DetsFile = "./dets/" ++ FileName ++ "_" ++ integer_to_list(DetsNum) ++ ".dets",
                    file:delete(DetsFile),
                    ?INFO("~w 日志dets:~w 为空 关闭并回到前一个dets处理", [Atom, DetsNum]),
                    open_dets(State#state{dets_num = DetsNum - 1});
                Err ->
                    ?ERR("~w 关闭dets失败:~w, ~w", [Atom, DetsNum, Err]),
                    State 
            end;
        _ ->
            State 
    end;
check_dets_empty(State) ->
    State.

%% dets里面的log也要提交
submit_dets(Client, Dets) ->
    do_submit_dets(Client, Dets, 200).
do_submit_dets(Client, _Dets, 0) ->
    Client;
do_submit_dets(Client, Dets, N) ->
    case dets:info(Dets, size) of
        0 -> Client;
        Size ->
            ?INFO("发送日志缓存数据~w==~w", [Dets, Size]),
            case dets:match_object(Dets, '_', ?LOG_BUFFER_MAX_NUM) of
                '$end_of_table' ->
                    Client;
                {Objects = [_ | _], _} ->
                    Logs = [Log || {_, Log = #{}} <- Objects],
                    Ret = 
                    case flume_ret(submit(Client, Logs)) of
                        {error, closed} -> log_flume:submit(Logs);
                        Ret1 -> Ret1
                    end,
                    case Ret of
                        {NewClient, {ok, 0}} ->
                            [dets:delete(Dets, Id) || #{"log_id" := Id} <- Logs],
                            do_submit_dets(NewClient, Dets, N - 1);
                        _Fail ->
                            ?ERR("提交日志失败 ~w", [_Fail]),
                            Client 
                    end;
                _Err ->
                    ?ERR("获取日志失败 ~w", [_Err]),
                    Client 
            end 
    end.

%%  
flume_ret({_, {{_, {_, {error, closed}}}, _}}) -> {error, closed};
flume_ret({_, {error, closed}}) -> {error, closed};
flume_ret(Ret) -> Ret.

%% 提交日志
submit(undefined, Logs) -> log_flume:submit(Logs);
submit(C, Logs) -> log_flume:submit(C, Logs).

%% 下一个状态
next_flume(undefined) -> undefined;
%% next_flume(C) -> C.
next_flume(C) ->
    try
        log_flume:close(C) 
    catch 
        E:X -> ?ERR("log_flume:close fail:~w ~w", [E, X]) 
    end,
    undefined.

%% 写文件日志
write_file_log(_F, _EncodeFun, #{"header_type" := <<"chat">>}) ->
    put(chat, true),
    true;
write_file_log(F, EncodeFun, Log) ->
    try
        case sys_env:get(log_txt_file) of 
            false -> pass;
            _ ->
                Bin = util:fbin("~ts~n", [list_to_binary(EncodeFun({struct, maps:to_list(Log)}))]),
                ok = file:write(F, Bin)
        end,
        true
    catch
        Type:Reason ->
            ?ERR("ERR===>Type:~w,Reason:~w", [Type, Reason]),
            false
    end.
