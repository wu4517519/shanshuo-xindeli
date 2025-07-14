%%----------------------------------------------------
%% 服务器 运行监控处理
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(server_monitor).
-behaviour(gen_server).
-export([error/1, error_log/1, info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {list = []}).
-include("common.hrl").
-define(tick_len, 50).

error(Code) ->
    info({error, Code}).

error_log({ErrLev, Title, Msg, Module, Line, Stack}) ->
    info({error_log, {ErrLev, Title, Msg, Module, Line, Stack, date:unixtime()}}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({error_log, Log}, State = #state{list = List}) when length(List) >= ?tick_len ->
    send([Log | List]),
    {noreply, State#state{list = []}};
handle_info({error_log, Log}, State = #state{list = List}) ->
    case List of 
        [] -> util:set_timer(tick, 60, do_send);
        _ -> pass 
    end,
    {noreply, State#state{list = [Log | List]}};

handle_info(do_send, State = #state{list = List}) ->
    send(List),
    {noreply, State#state{list = []}};

handle_info({error, Code}, State) ->
    case put(Code, ?true) of 
        undefined ->
            send_mail_warn(Code),
            util:set_timer({error, Code}, 1800, {clear_error, Code});
        _ -> skip 
    end,
    {noreply, State};

handle_info({clear_error, Code}, State) ->
    erase(Code),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 发送邮件警告
send_mail_warn(Code) ->
    case to_mail(Code) of 
        {Title, Msg} ->
            log_http:send("message/sendMessage", [{receiver, "252563398@qq.com"}, {title, Title}, {messages, Msg}]);
        _ -> skip 
    end.

to_mail(Code) -> {util:fbin(<<"线上服[~s]出现异常[~w]"/utf8>>, [sys_env:get(server_id), Code]), <<"具体情况请速度上线查看"/utf8>>}.

%% 发送错误信息
send([]) -> pass;
send(List) ->
    do_send("monitor/server", List).

do_send(Type, DataL) ->
    try 
        Data = lists:flatten(json:encode({struct,[{data,[{struct,to_log(Code)} || Code <- DataL]}]})),
        {Url, Key} = 
        case sys_env:get(platform) of 
            "lab" -> {lists:concat(["http://test-api.shiyuegame.com/index.php/", Type]), "1beac2efb7a5348e5146841e2734af9b"};
            "dev" -> {lists:concat(["http://test-api.shiyuegame.com/index.php/", Type]), "1beac2efb7a5348e5146841e2734af9b"};
            "local" -> {lists:concat(["http://test-api.shiyuegame.com/index.php/", Type]), "1beac2efb7a5348e5146841e2734af9b"};
            "release" -> {lists:concat(["http://test-api.shiyuegame.com/index.php/", Type]), "1beac2efb7a5348e5146841e2734af9b"};
            "release2" -> {lists:concat(["http://test-api.shiyuegame.com/index.php/", Type]), "1beac2efb7a5348e5146841e2734af9b"};
            _ -> {lists:concat(["http://api-monitor.shiyuegame.com/index.php/", Type]), "497413941b249cd6031a9083a097dfd9"} 
        end,
        Time = date:unixtime(),
        Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, Key])),
        List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {data, Data}],
        Body = game_lib:to_url_body_str(List),
        _Ret = httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []),
        ?DEBUG("log_http_ret==~s?~ts ~w", [Url, Body, _Ret])
    catch
        T:X ->
            ?ERR("发送出错 Type:~w data:~w error:~w:~w:~w", [Type, DataL, T, X, erlang:get_stacktrace()])
    end.

to_log({ErrLev, Title, Msg, Module, Line, Stack, Time}) ->
    case sys_env:get(ip) of 
        undefined ->
            [{error_level,ErrLev}, {error_message, Title}, {error_stack, util:fbin("~w", [Stack])}, {error_code, util:fbin("~w:~w", [Module, Line])}, {gameserver_no, sys_env:get(zone_id)}, {platform_name, ?l2b(sys_env:get(platform))}, {server_ver, ?l2b(sys_env:get(version))}, {ext, Msg}, {the_date_time, Time}];
        Ip ->
            [{error_level,ErrLev}, {error_message, Title}, {error_stack, util:fbin("~w", [Stack])}, {error_code, util:fbin("~w:~w", [Module, Line])}, {gameserver_no, sys_env:get(zone_id)}, {platform_name, ?l2b(sys_env:get(platform))}, {server_ver, ?l2b(sys_env:get(version))}, {ext, Msg}, {the_date_time, Time}, {ip, ?l2b(Ip)}] 
    end.
