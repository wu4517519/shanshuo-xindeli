%%----------------------------------------------------
%   杂项处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(misc).
-export([
    gm/2
    ,login/1
    ,push_time_reward/1
    ,get_time_reward/2
    ,apply_timer/1
    ,five_data_to_zero/3
    ,get_holiday_token/2
    ,get_pay_url/3
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("timer.hrl").
-include("avatar.hrl").
-include("holiday.hrl").
-include("charge.hrl").

%% @doc
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role = #role{m_var = MVar}, {next_reward}) ->
    AccTime = var:total_online_time(Role),
    case [I || I <- misc_data:list_time(), I > AccTime] of
        [T1 | _] ->
            NRole = Role#role{m_var = MVar#m_var{total_acc_time = T1, last_acc_time = date:unixtime()}},
            {ok, role_timer:set(#timer{id = time_timer, timeout = 1 * 1000, times = 1, m = ?MODULE, f = apply_timer}, NRole)};
        _ ->
            {ok, Role}
    end.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{id = Id, name = Name, face_id = FaceId, m_avatar = #m_avatar{used = UsedId}}) ->
    
    %% 同步排行榜上的角色数据
    rank_listener:update_val(name, Id, Name),
    rank_listener:update_val(face, Id, FaceId),
    rank_listener:update_val(avatar, Id, UsedId),
    
    push_time_reward(Role),
    {ok, set_timer(Role)}.

%% @doc 推送时间福利相关信息
-spec push_time_reward(#role{}) -> ok.
push_time_reward(Role) ->
    AccTime = var:total_online_time(Role),
    L = var:get_var(Role, acc, ?var_time_reward, []),
    Fun = fun(Id, Acc) ->
            case misc_data:get_time_items(Id) of
                {Time, _} -> [Time | Acc];
                _ -> Acc
            end
        end,
    CliL = lists:foldr(Fun, [], L),
    sys_conn:pack_send(10926, {AccTime, CliL}),
    ok.

%% @doc 领取时间福利
-spec get_time_reward(#role{}, Time::pos_integer()) -> {false, binary()}|{ok,#role{},pos_integer()}.
get_time_reward(Role = #role{}, 0) ->
    L = var:get_var(Role, acc, ?var_time_reward, []),
    case misc_data:list_ids() -- L of
        [Id | _] ->
            get_time_reward(Role, Id);
        _ ->
            {false, ?T("奖励已领取完毕")}
    end;
get_time_reward(Role, Id) ->
    AccTime = var:total_online_time(Role),
    case misc_data:get_time_items(Id) of
        {Time, _} when AccTime < Time ->
            {false, ?T("时间不足")};
        {Time, Items = [_ | _]} ->
            L = var:get_var(Role, acc, ?var_time_reward, []),
            case lists:member(Id, L) of
                true ->
                    {false, ?T("奖励已领取")};
                false ->
                    case misc_data:list_ids() -- L of
                        [Id | _] ->
                            GL = format:val_to_gain(Items, time_reward),
                            case role_gain:do_notice(Role, GL) of 
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    NRole = var:set_var(Role1, acc, ?var_time_reward, [Id | L]),
                                    log:log_gain(GL, Role, NRole, ?LS("注册时间福利"), util:fbin("id:~w，time:~w", [Id, Time])),
                                    push_time_reward(NRole),
                                    {ok, NRole, Time}
                            end; 
                        _ ->
                            {false, ?T("先领取前一个档次")}
                    end
            end;
        _ ->
            {false, ?T("奖励信息不存在")}
    end.

%% @doc 设置定时器
-spec set_timer(#role{}) -> #role{}.
set_timer(Role) ->
    AccTime = var:total_online_time(Role),
    case [I || I <- misc_data:list_time(), I > AccTime] of 
        [T1 | _] -> 
            role_timer:set(#timer{id = time_timer, timeout = (T1 - AccTime) * 1000, times = 1, m = ?MODULE, f = apply_timer}, Role);
        _ ->
            Role 
    end.

%% @doc 定时器处理
-spec apply_timer(#role{}) -> {ok, #role{}}.
apply_timer(Role) ->
    push_time_reward(Role),
    {ok, set_timer(Role)}.

%% @doc 处理5点变量转0点变量 (如果是在0-5点更新仍然会有问题，会补偿次数)
-spec five_data_to_zero(#role{}, pos_integer(), pos_integer()) -> #role{}.
five_data_to_zero(Role, OldVar, NewVar) ->
    Now = date:unixtime(),
    {_, {H, _, _}} = date:seconds_to_datetime(Now),
    case H < 5 of
        true ->  Role;
        _ ->
            case var:get_var(Role, five, OldVar, undefined) of
                undefined -> Role;
                OldVal ->
                    Role1 = var:del_var(Role, five, OldVar),
                    var:set_var(Role1, day, NewVar, OldVal)
            end
    end.

%% @doc 获取活动登录token
-spec get_holiday_token(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}, binary()}.
get_holiday_token(Role = #role{name = Name, account = Account}, Bid) ->
    case holiday_lib:get_open_holiday(Role, [Bid]) of
        Holiday = #holiday{camp_id = CampId} ->
            Now = date:unixtime(),
            {TokenEndTime, Token} = holiday_lib:get_tv_val(CampId, Bid, Role),
            case TokenEndTime > Now of
                true -> {ok, Role, Token};
                _ ->
                    Url = case sys_env:get(platform) of
                              "dev" -> lists:concat(["http://", "test.shiyue.com","/game/token/getTokenById"]);
                              "release2" -> lists:concat(["http://", "test.shiyue.com","/game/token/getTokenById"]);
                              "local" -> lists:concat(["http://", "test.shiyue.com","/game/token/getTokenById"]);
                              _ -> lists:concat(["https://", "api.shiyue.com","/game/token/getTokenById"])
                          end,
                    Time = date:unixtime(),
                    Key = "ZMIUClkQieIL7tElz7VSjVrT",
                    Query = string_util:to_string(game_lib:to_url_body_str([{account_id, Account}, {project_id, 11}, {ts, Time}])),
                    Sign =  binary_to_list(string_util:sha(Query ++ Key)),

                    List = [{account_id, Account}, {project_id, 11}, {sign, Sign}, {ts, Time}],
                    Body = game_lib:to_url_body_str(List),
                    ?DEBUG("~ts==>~ts", [Url, Body]),
                    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                        {ok, {_StatusLine, _Headers, RtnBody}} ->
                            {L} =  ejson:decode(RtnBody),
                            {_, Code} = lists:keyfind(<<"code">>, 1, L),
                            {_, Msg} = lists:keyfind(<<"message">>, 1, L),
                            case Code of
                                1000 ->                         % 参数错误
                                    ?ERR("[~w]获取活动登录token时失败:~w, msg=~ts", [Account, Code, Msg]),
                                    {false, Msg};
                                1101 ->                         % 未绑定身份证
                                    ?ERR("[~w]获取活动登录token时失败:~w, msg=~ts", [Account, Code, Msg]),
                                    {false, Msg};
                                0 ->                         % 已满18岁
                                    {_, {Data}} = lists:keyfind(<<"data">>, 1, L),
                                    NewToken = list_util:keyfind(<<"token">>, Data, <<>>),
                                    NewTokenEndTime = list_util:keyfind(<<"exp">>, Data, 0),
%%                                    ?INFO("~ts请求token成功:~w", [Name, {RtnBody, L, Data}]),
%%                                    ?INFO("请求token成功:~w", [NewToken]),
                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                    NewRole = holiday_lib:set_tv_val(CampId, Role, {NewTokenEndTime, NewToken}, ExpireSec),
                                    {ok, NewRole, NewToken};
                                _ ->
                                    ?ERR("[~w]获取活动登录token时失败:~w, msg=~ts", [Account, Code, Msg]),
                                    {false, Msg}
                            end;
                        {error, _Reason} ->
                            ?ERR("获取活动登录token时提交异常~w", [_Reason]),
                            {false, ?T("参数错误")};
                        Any ->
                            ?ERR("获取活动登录token时提交异常~w", [Any]),
                            {false, ?T("参数错误")}
                    end
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 获取第三方充值地址
get_pay_url(#role{id = {Rid, SrvId}, platform = Platform, zone_id = ZoneId, account = Account, channel = Channel, idfa = Idfa}, PackageId, NotifyUrl) ->
    case charge_data:get(PackageId) of 
        #charge_data{name = ChargeName, val = Amount} ->
            Url = case sys_env:get(platform) of
                "dev" -> lists:concat(["http://", "test.shiyue.com","/game/token/getPayUrl"]);
                "release2" -> lists:concat(["http://", "test.shiyue.com","/game/token/getPayUrl"]);
                "local" -> lists:concat(["http://", "test.shiyue.com","/game/token/getPayUrl"]);
                _ -> lists:concat(["https://", "api.shiyue.com","/game/token/getPayUrl"])
            end,
            Time = date:unixtime(),
            Key = "ZMIUClkQieIL7tElz7VSjVrT",
            ProductId = util:fbin("pay.~w", [PackageId]),
            %% local ext = roleVo.rid.."$$"..platform.."$$"..serverId.."$$"..channel.."$$"..prodId.."$$"..productName
            ExData = util:fbin("~w$$~s$$~w$$~s$$~w$$~ts$$ios_srv_pay", [Rid, Platform, ZoneId, Channel, PackageId, ChargeName]),
            List1 = [{account_id, Account}, {amount, Amount * 1.0}, {dev_str, Idfa}, {exdata, ExData}, {notify_url, NotifyUrl}, {product_id, ProductId}, {project_id, 11}, {role_id, Rid}, {srv_id, SrvId}, {subject, ChargeName}, {ts, Time}],
            List2 = [{K,urlencode(V)} || {K,V} <- List1],
            Query = string_util:to_string(game_lib:to_url_body_str(List2)),
            Sign =  binary_to_list(string_util:sha(Query ++ Key)),

            List = [{sign, Sign} | List2],
            Body = game_lib:to_url_body_str(List),
            ?DEBUG("~ts==>~ts", [Url, Body]),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    try 
                        ?DEBUG("~ts==>~ts ~w", [Url, Body, RtnBody]),
                    	{L} =  ejson:decode(RtnBody),
                    	{_, Code} = lists:keyfind(<<"code">>, 1, L),
                    	case Code of
                    	    0 ->                
                    	        {_, {Data}} = lists:keyfind(<<"data">>, 1, L),
                    	        PayUrl = list_util:keyfind(<<"url">>, Data, <<>>),
                    	        {?true, PayUrl};
                    	    _ ->
                    	        ?ERR("获取充值地址时提交异常~w", [L]),
                    	        {?false, <<>>}
                    	end 
                    catch 
                        E:X -> 
                           ?ERR("获取充值地址时提交异常~w ~w", [{E,X}, RtnBody]),
                           {?false, <<>>} 
                    end;
                Any ->
                    ?ERR("获取充值地址时提交异常~w", [Any]),
                    {?false, <<>>}
            end;
        _ -> 
            ?ERR("充值id不存在:~w", [PackageId]),
            {?false, <<>>}
    end.

urlencode(V) when is_binary(V) -> string_util:urlencode(V);
urlencode(V) -> V.
