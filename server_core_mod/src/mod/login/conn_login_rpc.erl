%% ---------------------------------------
%% 连接登录命令处理
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(conn_login_rpc).
-export([check/3, handle/3, check_can_login/3]).
-include("common.hrl").
-include("conn.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("vip.hrl").
-define(HEARTBEAT_PERIOD, 10).  %% 心跳包周期，单位：秒（这个要改的话要和客户端说好）
-define(HEARTBEAT_ENDURE_TIME, 4).  %% 心跳包误差可接受范围，单位：秒

-ifdef(dbg_socket).
-define(socket_debug, true).
-else.
-define(socket_debug, false).
-endif.

check(Code, Data, Conn) ->
    rpc_monitor:check(Code div 100, Code, Data, Conn).

%% 角色列表查询
roles_sql(<<"syios_djsdmm">>, AccGroup, Account) -> %% 闪烁之光主包 
    Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or acc_group = '3') order by login_time desc",
    {Sql, [Account, AccGroup]};
roles_sql(<<"syios_", _/binary>>, AccGroup, Account) -> %% ios马甲包
    Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or acc_group = '6') order by login_time desc",
    {Sql, [Account, AccGroup]};
%% roles_sql(<<"66_", _/binary>>, AccGroup, Account) -> %% oppo渠道
%%     Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or acc_group = '2') order by login_time desc",
%%     {Sql, [Account, AccGroup]};
roles_sql(<<"ssgc_", _/binary>>, AccGroup, Account) -> %% oppo渠道
    Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or acc_group = '2') order by login_time desc",
    {Sql, [Account, AccGroup]};
roles_sql(<<"9377", _/binary>>, AccGroup, Account) -> %% oppo渠道
    Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or acc_group = '2') order by login_time desc",
    {Sql, [Account, AccGroup]};
roles_sql(_, AccGroup, Account) -> 
    Sql = "SELECT rid, srv_id, name, lev, sex, career, face_id, is_online FROM role WHERE account = binary ? and (acc_group = ? or '0' = ?) order by login_time desc",
    {Sql, [Account, AccGroup, AccGroup]}.

%% 帐号登录处理（必须未登录过
handle(1110, {L}, Conn = #conn{account = <<>>, conn_pid = _ConnPid, ip = IP= {P1, P2, P3, P4}, port = Port}) ->
    Account0 = list_util:keyfind(<<"account">>, L, <<>>),
    Ts = ?b2i(list_util:keyfind(<<"timestamp">>, L, <<"0">>)),
    EnterSrvId = list_util:keyfind(<<"enter_srv_id">>, L, <<"">>),
    SdkSessionId = list_util:keyfind(<<"token">>, L, <<"">>),
    CliPlatform = list_util:keyfind(<<"platform">>, L, <<"">>),
    DeviceId = string_util:sub_en(list_util:keyfind(<<"device_id">>, L, <<"">>), 64),
    DeviceType = string_util:sub_en( list_util:keyfind(<<"device_type">>, L, <<"">>), 12),
    GetuiCid = list_util:keyfind(<<"gettui_cid">>, L, <<"">>),
    Sign = list_util:keyfind(<<"sign">>, L, <<"">>),
    LogSign = list_util:keyfind(<<"logsign">>, L, <<"">>),
    IDFA = case list_util:keyfind(<<"idfa">>, L, <<"">>) of
        <<>> -> DeviceId;
        IDFA1 -> IDFA1
    end,
    Channel = case list_util:keyfind(<<"channel">>, L, <<>>) of
        <<>> -> CliPlatform;
        ChannelId1 -> ChannelId1
    end,

    put(cli_ip, list_util:keyfind(<<"ip">>, L, <<"">>)),
    put(os_name, list_util:keyfind(<<"os">>, L, <<"">>)),
    put(app_name, list_util:keyfind(<<"app_name">>, L, <<"">>)),
    put(package_name, list_util:keyfind(<<"package_name">>, L, <<"">>)),
    put(package_version, list_util:keyfind(<<"package_version">>, L, <<"">>)),
    put(os_ver, list_util:keyfind(<<"os_ver">>, L, <<"">>)),
    put(carrier_name, string_util:sub_en( list_util:keyfind(<<"carrier_name">>, L, <<"">>), 16)),
    put(net_type, list_util:keyfind(<<"net_type">>, L, <<"">>)),
    put(resolution, list_util:keyfind(<<"resolution">>, L, <<"">>)),
    put(now_ver, list_util:keyfind(<<"now_ver">>, L, <<"">>)),
    put(srv_lock_ver, list_util:keyfind(<<"srv_lock_ver">>, L, <<"">>)),
    put('enter_srv_id', EnterSrvId),
    put('device_id', DeviceId),
    put('device_type', DeviceType),
    put('getui_cid', GetuiCid),
    put(channel, Channel),
    put(emulator, list_util:keyfind(<<"emulator">>, L, <<"">>)),
    case auth_ticket(Account0, sys_env:get(platform), Channel, SdkSessionId, Ts, Sign, L) of
        false -> 
            ?INFO("auth_ticket 验证失败!!!account:~s Platform ~s SessionId:~s Sign:~s", [Account0,CliPlatform,SdkSessionId,Sign]), 
            {stop, {2, ?T("登录验证失败"), [], 0}};
        {false, Msg} ->
            ?INFO("auth_ticket 验证失败!!!Msg ~s", [Msg]), 
            {stop, {2, Msg, [], 0}};
        {true, Account} ->
            case auth_logsign(IDFA, Account0, LogSign, L) of
                true ->
                    case check_can_login(Account, sys_env:get(platform), IP) of
                        {error, Msg} ->
                            {stop, {4, Msg, [], 0}};
                        {ok} ->
                            AccGroup = login_rpc:acc_group(Channel),
                            {Sql, SqlArgs} = roles_sql(Channel, AccGroup, Account),
                            case db:get_all(Sql, SqlArgs) of
                                {error, _} ->           %% 加载失败
                                    {stop, {?false, ?T("获取角色列表信息失败"), [], 0}};
                                {ok, List} -> %% 加载成功
                                    case List =:= [] andalso get(create_role_end_time) =/= undefined andalso date:unixtime() > get(create_role_end_time) of
                                        %% true ->
                                        %%     {stop, {2, ?T("登录解析失败2"), [], 0}};
                                        _ ->
                                            NewList = [[Rid, SrvId, role_misc:name(Name), Lev, Sex, Career, util:if_true(FaceId == 0, partner_data:get_constant(hero_man), FaceId), IsOnline] || [Rid, SrvId, Name, Lev, Sex, Career, FaceId, IsOnline] <- List],
                                            Ids = [{Rid, SrvId1} || [Rid, SrvId1 | _] <- List],
                                            put('role_ids', Ids),
                                            put('idfa', IDFA),
                                            %% erlang:register(list_to_atom(binary_to_list(unicode:characters_to_binary(lists:concat(["conn_", ?b2l(Account), "_", P1, "_", P2, "_", P3, "_", P4, "_", Port])))), self()), %% 注册一个名字，方便查看进程状态
                                            {reply, {?true, <<>>, NewList, ?career_normal}, Conn#conn{account = Account, max_recv_size = ?role_max_recv_size, debug = ?socket_debug}}
                                    end
                            end
                    end;
                _ ->
                    {stop, {2, ?T("登录解析失败"), [], 0}} 
            end
    end;

handle(1190, {}, #conn{account = Account, pid_object = Pid}) ->
    ok;
    %% Now = date:unixtime(ms),
    %% Diff = case put(last_heartbeat_1190, Now) of
    %%     undefined -> 8000;
    %%     Last -> Now - Last 
    %% end,
    %% case Account of 
    %%    <<"240594">> ->
    %%        ?ERR("[~s][Ping:~w, Diff:~w]", [Account, Now, Diff]);
    %%    _ -> skip 
    %% end,
    %% case Diff < 6600 of
    %%     false ->
    %%         put(bad_heartbeat_count_1190, 0),
	%%     ok;
    %%     true ->
    %%         Count = case get(bad_heartbeat_count_1190) of
    %%             undefined ->
    %%                 put(bad_heartbeat_count_1190, 1),
    %%                 1;
    %%             LastCount ->
    %%                 put(bad_heartbeat_count_1190, LastCount + 1),
    %%                 LastCount+1
    %%         end,
    %%         case Count>3 of
    %%             true ->
    %%                  case is_pid(Pid) of
    %%                      true when Count =:= 5 ->
    %%                          role:apply(async, Pid, {log, apply_log, [{log_up_speed, Count, Diff}]}),
	%% 		     sys_conn:pack_send(self(), 12743, {?T("检测到您正在使用第三方插件，您的帐号有被盗的风险，请前往官方渠道下载游戏谢谢！")}),
	%% 		     ?ERR("帐号[~s]的网络不稳定或者使用了加速器[Ping:~w, Count:~w, Diff:~w]", [Account, Now, Count, Diff]),
    %%                          ok;
    %%                      _ -> skip
    %%                  end,
	%% 	    ok;
    %%                 %% {stop, ?T("网络不稳定，无法继续游戏，请刷新后重试")};
    %%             false ->  
	%% 	   ok
    %%         end
    %% end;

%% 
handle(1197, Data, Conn) ->
    rpc_monitor:prev_cmd(Data, Conn);

handle(1198, {Time}, _Conn) ->
    {reply, {Time}};

handle(1199, {}, #conn{account = Account, pid_object = Pid}) ->
    Now = date:unixtime(),
    Diff = case get(last_heartbeat) of
        undefined -> 0;
        Last -> Last + ?HEARTBEAT_PERIOD - Now
    end,
    put(last_heartbeat, Now),
    case Diff > ?HEARTBEAT_ENDURE_TIME of
        false ->
            put(bad_heartbeat_count, 0),
            {reply, {Now}};
        true ->
            Count = case get(bad_heartbeat_count) of
                undefined ->
                    put(bad_heartbeat_count, 1),
                    1;
                LastCount ->
                    put(bad_heartbeat_count, LastCount + 1),
                    LastCount+1
            end,
            case Count>5 of
                true ->
                     %% case is_pid(Pid) of
                     %%     true ->
                     %%         role:apply(async, Pid, {log, apply_log, [{log_up_speed, Count}]}),
                     %%         ok;
                     %%     _ -> skip
                     %% end,
                    ?ERR("帐号[~s]的网络不稳定或者使用了加速器[Ping:~w, Diff:~w]", [Account, Now, Diff]),
                    {stop, ?T("网络不稳定，无法继续游戏，请刷新后重试")};
                false ->
                    {reply, {Now}}
            end
    end;

handle(_Cmd, _Data, _Conn) ->
    ?ERR("异常命令[Cmd:~w]", [_Cmd]),
    {stop, unknown_cmd}.

%% ticket验证
-ifdef(disable_auth).
auth_ticket(<<>>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    {false, ?T("当前帐号异常")};
auth_ticket(Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    {true, Account}.
auth_logsign(_Idfa, _Account, _LogSign, _L) ->
    true.
-else.
auth_ticket(<<"bingniao_uevdevvrk1">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk2">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk3">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk4">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk5">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk6">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk7">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk8">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk9">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk10">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uevdevvrk11">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_uluansu313">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_ubitong384">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_ujipa17649">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<"bingniao_umudao0590">>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) -> {false, ?T("当前帐号异常")};
auth_ticket(<<>>, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _L) ->
    {false, ?T("当前帐号异常")};
auth_ticket(Account, _Platform, _ChannelId, <<"__shiyuegame2016__">>, _Ts, _Sign, _LoginArgs) -> %% 内部测试号 免验证
    put(check_can_login, true),
    {true, Account};
auth_ticket(Account, _Platform, <<"release2">>, _SessionId, _Ts, _Sign, _LoginArgs) -> %% 内部测试号 免验证
    put(check_can_login, true),
    {true, Account};
auth_ticket(Account, _Platform, <<"release2gy">>, _SessionId, _Ts, _Sign, _LoginArgs) -> %% 内部测试号 免验证
    put(check_can_login, true),
    {true, Account};
auth_ticket(Account, _Platform = "tanwan", _ChannelId, SessionId, _Ts, _Sign, _LoginArgs) -> %% 贪玩 验证
    Url = "http://face.693975.com/mpsw/oauth.php",
    LoginKey = "82838ca8fb7ae5084811d36e97b7d2cf",
    <<"tanwan_", Account0/binary>> = Account,
    Sign = util:md5(lists:concat(["440", ?b2l(Account0), ?b2l(SessionId), LoginKey])),
    Body = util:fbin("appid=440&uid=~ts&state=~ts&flag=~ts", [Account0, SessionId, Sign]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            %%             ?INFO("{_StatusLine, _Headers, RtnBody} ~w", [{_StatusLine, _Headers, RtnBody}]),
            case ejson:decode(RtnBody) of
                {L} ->
                    case lists:keyfind(<<"code">>, 1, L) of 
                        {_, 1} ->
                            {true, Account};
                        _ ->
                            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败4! return_json: ~w", [Account, SessionId, Sign, L]),
                            false 
                    end;
                Other ->
                    ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败3! Other: ~w", [Account, SessionId, Sign, Other]),
                    false
            end;
        {error, _Reason} ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败1!~w", [Account, SessionId, Sign, _Reason]),
            false;
        Any ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败2!~w", [Account, SessionId, Sign, Any]),
            false
    end;
auth_ticket(Account, _Platform = "tanwan", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    false;
auth_ticket(Account, _Platform, <<"__bingniao", _/binary>>, SessionId, _Ts, _Sign, _LoginArgs) -> %% 冰鸟 验证
    Url = "http://token.aiyinghun.com/user/token",
    LoginKey = "82838ca8fb7ae5084811d36e97b7d2cf",
    GameId = "",
    ChannelId = "",
    AppId = "",
    <<"bingniao_", Account0/binary>> = Account,
    Str = util:flist("appId=~tschannelId=~tsextra=~tsgameId=~tssid=~ts~ts", [AppId, ChannelId, SessionId, GameId, Account0, LoginKey]),
    Sign = util:md5(Str),
    Body = util:fbin("gameId=~ts&channelId=~ts&appId=~ts&sid=~ts&extra=~ts&sign=~ts", [GameId, ChannelId, AppId, Account0, SessionId, Sign]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            %%             ?INFO("{_StatusLine, _Headers, RtnBody} ~w", [{_StatusLine, _Headers, RtnBody}]),
            case ejson:decode(RtnBody) of
                {L} ->
                    case lists:keyfind(<<"ret">>, 1, L) of 
                        {_, 0} ->
                            {true, Account};
                        _ ->
                            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败4! return_json: ~w", [Account, SessionId, Sign, L]),
                            false 
                    end;
                Other ->
                    ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败3! Other: ~w", [Account, SessionId, Sign, Other]),
                    false
            end;
        {error, _Reason} ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败1!~w", [Account, SessionId, Sign, _Reason]),
            false;
        Any ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败2!~w", [Account, SessionId, Sign, Any]),
            false
    end;
auth_ticket(Account, "manling__", _ChannelId, SessionId, _Ts, _Sign, _LoginArgs) -> %% 内部测试号 免验证
    AppKey = "c8002c44bfb273a09f83b4fd964a943a",
    Account1 = case Account of 
        <<"ml_", Account0/binary>> -> Account0;
        _ -> Account 
    end,
    Sign = util:md5(lists:concat(["userID=", ?b2l(Account1), "token=", ?b2l(SessionId), AppKey])),
    Url = "http://usdk.manlinggame.com/user/verifyAccount",
    List = [{<<"userID">>, Account1}, {<<"token">>, SessionId}, {<<"sign">>, Sign}],
    Body = game_lib:to_url_body_str(List),
    ?DEBUG("===================account:~s => ~s SessionId:~s Sign:~s AppKey:~s Body=~s", [Account, Account1, SessionId, Sign, AppKey, Body]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            %%             ?INFO("{_StatusLine, _Headers, RtnBody} ~w", [{_StatusLine, _Headers, RtnBody}]),
            case ejson:decode(RtnBody) of
                {[{<<"data">>,{[{<<"userID">>, _} | _]}}, {<<"state">>, 1}]} ->
                    {true, Account};
                Other ->
                    ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败3! Other: ~w", [Account, SessionId, Sign, Other]),
                    false
            end;
        {error, _Reason} ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败1!~w", [Account, SessionId, Sign, _Reason]),
            false;
        Any ->
            ?ERR("[Account:~s SessionId:~s Sign:~s]验证失败2!~w", [Account, SessionId, Sign, Any]),
            false
    end;
auth_ticket(Account, "symlf", ChannelId = <<"syios_supersszg">>, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 内部测试号 免验证
    AppKey = "ZMIUClkQieIL7tElz7VSjVrT",
    Tick = util:md5(lists:concat([?b2l(Account), Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver)]),
            %% server_monitor:error(5),
            false 
    end;
%% auth_ticket(Account, "symlf", ChannelId = <<"syios",_/binary>>, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 andalso (ChannelId =:= <<"syios_symphony">>) -> %% 内部测试号 免验证
%%     AppKey = "ZMIUClkQieIL7tElz7VSjVrT",
%%     Tick = util:md5(lists:concat([?b2l(Account), Ts, AppKey])),
%%     case Tick =:= SessionId of 
%%         true -> {true, Account};
%%         false -> 
%%             ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver)]),
%%             %% server_monitor:error(5),
%%             false 
%%     end,
%%     {true, Account};
auth_ticket(Account, "symlf", ChannelId = <<"sy_win">>, SessionId, Ts, _Sign, _LoginArgs) -> %% 
    %% {true, Account};
    AppKey = "ZMIUClkQieIL7tElz7VSjVrT",
    Tick = util:md5(lists:concat([?b2l(Account), Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver)]),
            %% server_monitor:error(5),
            false 
    end;
auth_ticket(Account, "symlf", ChannelId = <<"syios",_/binary>>, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 
    AppKey = "ZMIUClkQieIL7tElz7VSjVrT",
    Tick = util:md5(lists:concat([?b2l(Account), Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s package_name=~ts package_ver=~ts", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver), get(package_name), get(package_version)]),
            %% server_monitor:error(5),
            false 
    end;
auth_ticket(Account, "symlf", ChannelId, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 内部测试号 免验证
    AppKey = "d1bc09cd7424e811c176c78726de4702",
    Tick = util:md5(lists:concat([?b2l(Account), "-", Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s package_name=~ts package_ver=~ts", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver), get(package_name), get(package_version)]),
            %% server_monitor:error(5),
            false 
    end;
    %% {true, Account};
auth_ticket(Account, _Platform = "symlf", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    NewAccFlag = is_new_account(Account, _ChannelId),
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts new_account=~w now_ver=~s lock_ver=~ts", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign, NewAccFlag, get(now_ver), get(srv_lock_ver)]),
    put(login_auth_fail, false),
    {true, Account};
    %% case sys_env:get(open_timestamp) > 1573056000 of
    %%     true ->
    %%         ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    %%         false;
    %%     _ ->
    %%         {true, Account} 
    %% end;
auth_ticket(Account, "symix", ChannelId, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 内部测试号 免验证
    AppKey = "d1bc09cd7424e811c176c78726de4702",
    Tick = util:md5(lists:concat([?b2l(Account), "-", Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s package_name=~ts package_ver=~ts", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver), get(package_name), get(package_version)]),
            %% server_monitor:error(5),
            false 
    end;
    %% {true, Account};
auth_ticket(Account, _Platform = "symix", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    %% case sys_env:get(open_timestamp) > 1573056000 of
    %%     true ->
    %%         ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    %%         false;
    %%     _ ->
    %%         {true, Account} 
    %% end;
    NewAccFlag = is_new_account(Account, _ChannelId),
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts new_account=~w now_ver=~s lock_ver=~ts", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign, NewAccFlag, get(now_ver), get(srv_lock_ver)]),
    {true, Account};
auth_ticket(Account, "symix2", ChannelId, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 内部测试号 免验证
    AppKey = "d1bc09cd7424e811c176c78726de4702",
    Tick = util:md5(lists:concat([?b2l(Account), "-", Ts, AppKey])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case Tick =:= SessionId andalso Ts + 15 * 3600 > Now of 
        true -> {true, Account};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s package_name=~ts package_ver=~ts", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver), get(package_name), get(package_version)]),
            %% server_monitor:error(5),
            false 
    end;
    %%{true, Account};
auth_ticket(Account, _Platform = "symix2", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    %% case sys_env:get(open_timestamp) > 1573056000 of
    %%     true ->
    %%         ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    %%         false;
    %%     _ ->
    %%         {true, Account} 
    %% end;
    NewAccFlag = is_new_account(Account, _ChannelId),
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts new_account=~w now_ver=~s lock_ver=~ts", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign, NewAccFlag, get(now_ver), get(srv_lock_ver)]),
    {true, Account};
auth_ticket(<<"9377_", Account0/binary>> = Account, "9377", ChannelId, SessionId, Ts, _Sign, _LoginArgs) when Ts > 0 -> %% 内部测试号 免验证
    AppKey = 
    case ChannelId of  
        <<"syios_9377">> -> "6a9a7b3ce5f1e592242f813cb530770c";
        <<"9377_synn">> -> "616473d3a59c2c0fd91ebbe33c0cb096";
        <<"9377_ios">> -> "539e788a7754c4af95d489183ef1739d";
        _ -> "8651cf548ba895bb896d01e106c718ca"
    end,
    Tick = util:md5(lists:concat([?b2l(Account0), Ts, AppKey])),
    Tick1 = util:md5(lists:concat([?b2l(Account0), Ts, "616473d3a59c2c0fd91ebbe33c0cb096"])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case (Tick =:= SessionId orelse Tick1 =:= SessionId) andalso Ts + 15 * 3600 > Now of 
        true -> {true, acc_9377_mapping(Account)};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver)]),
            %% server_monitor:error(5),
            false 
    end;
    %% {true, Account};
auth_ticket(Account, _Platform = "9377", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    false;
auth_ticket(<<"9377_", Account0/binary>> = Account, "9377ios", ChannelId, SessionId, Ts, _Sign, _LoginArgs) -> %% 内部测试号 免验证
    AppKey = 
    case ChannelId of  
        <<"syios_9377">> -> "6a9a7b3ce5f1e592242f813cb530770c";
        <<"9377_synn">> -> "616473d3a59c2c0fd91ebbe33c0cb096";
        <<"9377_ios">> -> "539e788a7754c4af95d489183ef1739d";
        _ -> "8651cf548ba895bb896d01e106c718ca"
    end,
    Tick = util:md5(lists:concat([?b2l(Account0), Ts, AppKey])),
    Tick1 = util:md5(lists:concat([?b2l(Account0), Ts, "6a9a7b3ce5f1e592242f813cb530770c"])),
    Tick2 = util:md5(lists:concat([?b2l(Account0), Ts, "539e788a7754c4af95d489183ef1739d"])),
    Now = date:unixtime(),
    put(create_role_end_time, Ts + 3000),
    case (Tick =:= SessionId orelse Tick1 =:= SessionId orelse Tick2 =:= SessionId) andalso Ts + 15 * 3600 > Now of 
        true -> {true, acc_9377_mapping(Account)};
        false -> 
            ?ERR("sign error account:~s, token=~s ts=~w tick=~s channelId=~s now_ver=~s", [Account, SessionId, Ts, Tick, ChannelId, get(now_ver)]),
            %% server_monitor:error(5),
            false 
    end;
    %% {true, Account};
auth_ticket(Account, _Platform = "9377ios", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    false;
auth_ticket(<<"bingniao_", Account0/binary>> = Account, "icebird", ChannelId, SessionId, Ts, Sign, LoginArgs) -> %% 内部测试号 免验证
    Resq = list_util:keyfind(<<"icebird_resp">>, LoginArgs, <<>>),
    Ret = 
    case ejson:decode(Resq) of
        {L} ->
            Sign2 = list_util:keyfind(<<"sy_sign2">>, L, <<>>),
            Time = list_util:keyfind(<<"sy_time">>, L, 0),
            Tick = util:md5(lists:concat(["__sszg_2019__", ?b2l(Account0), ?b2l(SessionId)])),
            Tick2 = util:md5(lists:concat(["___sszg_2019___", ?b2l(Account0), ?b2l(SessionId), Time])),
            put(icebird_args, L),
            put(create_role_end_time, Time + 1800),
            case Tick =:= Sign andalso Sign2 =:= Tick2 andalso date:unixtime() - Time < 5 * 3600 of
                true ->
                    {true, Account};
                _ ->
                    false 
            end;
        _Other ->
            false
    end,
    case Ret of 
        false ->
            ?ERR("icebird sign error account:~s, token=~s ts=~w channelId=~s now_ver=~s resp=~ts ~w", [Account, SessionId, Ts, ChannelId, get(now_ver), Resq, get(icebird_args)]),
            %% {true, Account};
            false;
        _ ->
            Ret
    end;
    %% {true, Account};
auth_ticket(Account, _Platform = "icebird", _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    ?INFO("auto_ticket_not_match= ~ts platform=~ts, channel=~ts sessionid=~ts, ts=~w sign=~ts ", [Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign]),
    false;
auth_ticket(Account, _Platform, _ChannelId, _SessionId, _Ts, _Sign, _LoginArgs) ->
    {true, Account}.

auth_logsign(<<"windows">>, _Account, _LogSign, _L) ->
    true;
auth_logsign(_, Account, LogSign, L) ->
    %% ?INFO("auth_logsign 验证失败!!!account:~s LogSign:~s", [Account0,LogSign]), 
    %% local logsign = cc.CCGameLib:getInstance():logsign(table.concat({self.account, device_id, idfa, channel, gettui_cid}, ''))
    DeviceId = list_util:keyfind(<<"device_id">>, L, <<"">>),
    Idfa = list_util:keyfind(<<"idfa">>, L, <<"">>),
    Channel = list_util:keyfind(<<"channel">>, L, <<"">>),
    GetuiCId = list_util:keyfind(<<"gettui_cid">>, L, <<"">>),
    IsEmulator = list_util:keyfind(<<"emulator">>, L, <<"">>),
    Ip = list_util:keyfind(<<"ip">>, L, <<"">>),
    S = <<Account/binary, DeviceId/binary, Idfa/binary, Channel/binary, GetuiCId/binary, IsEmulator/binary, Ip/binary>>, 
    Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), binary_to_list(S), ?OSS_CLI_KEY])),
    Flag = Sign == LogSign,
    case Flag of 
        true -> ?DEBUG("account=~s, DeviceId=~s, idfa=~s, channel=~s, getui_cid=~s emulator=~s sign=~s logsign=~s ret=~s", [Account, DeviceId, Idfa, Channel, GetuiCId, IsEmulator, Sign, LogSign, Flag]);
        _ -> ?ERR("account=~s, DeviceId=~s, idfa=~s, channel=~s, getui_cid=~s emulator=~s sign=~s logsign=~s ret=~s", [Account, DeviceId, Idfa, Channel, GetuiCId, IsEmulator, Sign, LogSign, Flag])
    end,
    Flag.

-endif.

acc_9377_mapping(Acc = <<"9377_", Account0/binary>>) ->
    case acc_9377_mapping_data:get(Account0) of
        undefined -> Acc;
        Account1 -> <<"9377_", Account1/binary>> 
    end;
acc_9377_mapping(Acc) ->
    Acc.

%% 判断是否可以登录
check_can_login(Account, _Platform, IP) ->
    case get(check_can_login) of
        true -> {ok};
        _ ->
            case ip_mgr:is_blocked(IP) of
                true -> {error, ?T("IP被封，无法登录")};
                _ ->
                    case ip_mgr:is_white(IP) orelse ip_mgr:is_white_acc(Account) of
                        true ->
                            put(check_can_login, true),
                            put(white_ip, true),
                            {ok};
                        _ ->
                            case sys_env:get(is_maintain) of
                                1 ->
                                    {error, ?T("服务器维护中，请等待...")};
                                _ ->
                                    Now = date:unixtime(),
                                    case game_lib:server_open_time() of
                                        OpenTs when Now < OpenTs ->
                                            {{_Y, Mon, Day}, {H, Min, _Sec}} = sys_env:get(open_datetime),
                                            {error, util:fbin(?T("~ts将于~w月~w号~w:~w火爆开启！敬请期待！"), [sys_env:get(zone_name), Mon, Day, H, Min])};
                                        _ ->
                                            put(check_can_login, true),
                                            {ok}
                                    end
                            end
                    end
            end
    end.

is_new_account(Account, Channel) ->
    case game_lib:register_host() of
        "" -> false;
        undefined -> false;
        Host ->
            Url = binary_to_list(util:fbin("http://~s/index.php/role/is_new_account", [Host])),
            AccGroup = login_rpc:acc_group(Channel),
            List = [{"account", Account},{acc_group, AccGroup}],
            Body = game_lib:to_url_body_str(List),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case catch util:string_to_term(RtnBody) of
                        {ok, Ret} -> Ret;
                        _ -> false 
                    end;
                _ -> false 
            end 
    end.
