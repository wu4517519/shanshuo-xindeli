%%----------------------------------------------------
% 问卷
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(questionnaire).
-export([
    push_status/1
    ,get_quest/1
    ,quest_list/1
    ,sumbit/2
    ,award/1
]).
-include("common.hrl").
-include("role.hrl").
-include("questionnaire.hrl").
-include("var.hrl").
-include("assets.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("link.hrl").
-include("vip.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 推送问卷状态
-spec push_status(all|#role{}) -> ok.
push_status(all) ->
    role_group:apply(world, {?MODULE, push_status, []});
push_status(Role) ->
    Now = date:unixtime(),
    #questionnaire_total{start_time = StartTime,  end_time = EndTime} = get_quest(Role),
    Data = 
    case Now >= StartTime andalso Now < EndTime of 
        true ->
            {Status, _} = var:get_var(Role, timeout, ?var_time_out_questionnaire, {0, 0}),
            {?true, StartTime, EndTime, Status};
        _ ->
            {?false, 0, 0, 0}
    end,
    sys_conn:pack_send(24600, Data),
    ok.

%% @doc 获取问卷基本信息
-spec get_quest(#role{}) -> #questionnaire_total{}.
get_quest(#role{lev = Lev, assets = #assets{gold_acc = GoldAcc}}) ->
    Now = date:unixtime(),
    Ms = ets:fun2ms(fun(I = #questionnaire_total{start_time = ST, end_time = ET, min_lev = MinLev, max_lev = MaxLev, recharge_min = ChargeMin, recharge_max = ChargeMax})
                      when Now >= ST 
                     andalso Now < ET 
                     andalso Lev >= MinLev
                     andalso Lev < MaxLev
                     andalso GoldAcc >= ChargeMin
                     andalso GoldAcc < ChargeMax
                      -> I end),
    case ets:select(questionnaire_total, Ms, 1) of 
        {[I | _], _} -> I;
        _ -> #questionnaire_total{} 
    end.

%% @doc 获取答题信息
-spec quest_list(#role{}) -> [#questionnaire{}].
quest_list(Role) ->
    #questionnaire_total{id = Id} = get_quest(Role),
    case ets:lookup(questionnaire, Id) of 
        [{Id, L}] ->
            Now = date:unixtime(),
            put(questionnaire_total, Id),
            put(questionnaire_start_time, Now),
            L;
        _ -> []
    end.

%% @doc 提交答卷
-spec sumbit(#role{}, list()) -> {ok, #role{}} | {false, bitstring()}.
sumbit(Role, RetList) ->
    Now = date:unixtime(),
    case var:get_var(Role, timeout, ?var_time_out_questionnaire, {0, 0}) of
        {0, _} ->
            case ets:lookup(questionnaire_total, get(questionnaire_total)) of 
                [#questionnaire_total{id = Id, end_time = EndTime}] ->
                    case ets:lookup(questionnaire, Id) of 
                        [{Id, L}] ->
                            case check_ret(L, RetList) of
                                true ->
                                    case do_submit(Role, RetList) of
                                        {false, Msg} ->
                                            {false, Msg};
                                        _ ->
                                            NRole = var:set_var(Role, {timeout, EndTime}, ?var_time_out_questionnaire, {?questionnaire_status_award, Now}),
                                            push_status(NRole),
                                            {ok, NRole}
                                    end;
                                {false, Reason} ->
                                    {false, Reason}
                            end;
                        _ ->
                            {false, ?T("查找不到答题信息")}
                    end;
                _ ->
                    {false, ?T("没有找到相关问卷信息")}
            end;
        _ ->
            {false, ?T("已经领取过奖励啦")}
    end.
check_ret([], _RetList) ->
    true;
check_ret([#questionnaire{id = Id, must = Must} | T], RetList) ->
    case lists:keyfind(Id, 1, RetList) of 
        {Id, _, <<>>} when Must =:= ?true ->
            {false, ?T("答题不完整")};
        {Id, _, _Ret} ->
            check_ret(T, RetList);
        _ ->
            {false, ?T("有题未作答")}
    end.

%% @doc 领取奖励
-spec award(#role{}) -> {ok, #role{}} | {false, bitstring()}.
award(Role) ->
    case var:get_var(Role, timeout, ?var_time_out_questionnaire, {0, 0}) of
        {0, _} ->
            {false, ?T("提交问卷信息后才能领取奖励")};
        {?questionnaire_status_award, _AwardTime} ->
            #questionnaire_total{id = Id} = get_quest(Role),
            case ets:lookup(questionnaire_total, Id) of
                [#questionnaire_total{rewards = Rewards, end_time = EndTime}] ->
                    Gain = format:val_to_gain(Rewards, questionnaire_award),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_问卷调查"), util:fbin(?T("问卷奖励领取, id:~w"), [Id])),
                            Now = date:unixtime(),
                            NewRole = var:set_var(NRole, {timeout, EndTime}, ?var_time_out_questionnaire, {?questionnaire_status_finish, Now}),
                            push_status(NewRole),
                            {ok, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("没有找到相关问卷信息")}
            end;
        _ ->
            {false, ?T("奖励已领取")}
    end.

%% @doc 同步后台数据
do_submit(Role = #role{account = Account, id = {Rid, _SrvId}, platform = Platform, zone_id = ZoneId, channel = ChannelName, name = Name, lev = Lev, link = #link{ip = IP}, m_vip = #m_vip{lev = VipLev}, assets = #assets{vip_exp = VipExp}}, RetList) ->
    case role_misc:check_cd(questionnaire_cd_time, ?minu_ms(10)) of
        false ->
            {false, ?T("提交过于频繁，请10分后再发送")};
        true ->
            Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/message/answer"]),
            Time = date:unixtime(),
            OpenTime = util:get(questionnaire_start_time, Time - 30),
            AnswerTime = Time - OpenTime,
            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
            IPStr = log_util:ipstr(IP),

            #questionnaire_total{id = QId} = get_quest(Role),

            RetList2 = lists:flatten(json:encode({struct,[{data,[{struct,[{option_id,Id},{type,Type},{option,Str}]} || {Id,Type,Str} <- RetList]}]})),
            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {platform_name, Platform}, {channel_name, ChannelName}, {gameserver_no, ZoneId}, {fill_time, AnswerTime},
                {quest_id, QId}, {role_id, Rid}, {role_name, Name}, {account, Account}, {lv, Lev}, {post_time, Time}, {ip, IPStr}, {vip_lv, VipLev}, {amount, VipExp div 10}, {answer, RetList2}],
            Body = game_lib:to_url_body_str(List),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {[{<<"success">>, true} | _]} ->
                            {ok, Role};
                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                            {false, Msg};
                        _ ->
                            ?ERR("ret==>~w", [RtnBody]),
                            {false, ?T("提交失败")}
                    end;
                {error, _Reason} ->
                    ?ERR("反馈接口提交异常~w", [_Reason]),
                    {false, ?T("提交失败")};
                Any ->
                    ?ERR("反馈接口提交异常~w", [Any]),
                    {false, ?T("提交失败")}
            end
    end.