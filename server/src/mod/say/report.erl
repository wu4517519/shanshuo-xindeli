%%----------------------------------------------------
%% 举报接口
%%
%% @author 
%%----------------------------------------------------
-module(report).
-export([
    report/6
    ,face_report/4
]).
-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("var.hrl").

%% 举报功能
report(#role{id = {TargetId, TargetSrvId}}, TargetId, TargetSrvId, _ReportType, _Directions, _EvidenceL) ->
    {false, ?T("不能举报自己哟")};
report(_Role, _TargetId, _TargetSrvId, _ReportType, <<>>, []) ->
    {false, ?T("请勾选证据或输入理由")};
report(Role = #role{id = RoleId = {Rid, _SrvId}, platform = Platform, zone_id = ZoneId, channel = ChannelName, lev = Lev, name = Name}, TargetId, TargetSrvId, ReportType, Directions, EvidenceL) ->
    ReportLists = case ReportType of 
        6 -> var:get_var(Role, day, ?var_day_face_report_role_id, []);
        _ -> var:get_var(Role, day, ?var_day_report_role_id, [])
    end,
    TarRoleId = {TargetId, TargetSrvId},
    case check_can_report([lev, num, cd_time], Role, #{varL => ReportLists, id => TarRoleId}) of
        {false, Msg} ->
            {false, Msg};
        ok ->
            case role_robot:get_role(TarRoleId) of
                {ok, #role_robot{lev = TargetLev, channel = TargetChannelName, platform = TargetPlatform, zone_id = TargetZoneId, name = TargetName, account = TargetAccount, vip_lev = TargetVipLev}} ->
                    Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/message/report"]),
                    Time = date:unixtime(),
                    Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
                    TargetSayHistory = list_util:keyfind(TarRoleId, util:get(report_target_history, []), []),
                    Fun = fun(EvId, Acc) ->
                        case lists:keyfind(EvId, 1, TargetSayHistory) of
                            {_, _, SayMsg} ->
                                case Acc of
                                    <<>> -> SayMsg;
                                    _ -> <<Acc/binary, "，"/utf8, SayMsg/binary>>
                                end;
                            _ -> Acc
                        end
                    end,
                    Evidence = lists:foldl(Fun, <<"say:"/utf8>>, EvidenceL), %% 举报内容
                    NewDirections = case Directions of
                                        <<>> ->  <<"默认值"/utf8>>;
                                        _ -> Directions
                                    end,
                    Source = integer_to_binary(ReportType),   %% 聊天记录举报
                    ReportTypeName = get_report_type(ReportType),
                    Extend = lists:flatten(json:encode({struct,[{rid, TargetId}, {name, TargetName}]})),
                    List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {platform_name, TargetPlatform}, {gameserver_no, TargetZoneId}, {channel_name, TargetChannelName}, {violators_id, TargetId}, {violators_lvl, TargetLev}, {violators_name, TargetName}, {account, TargetAccount}, {type_name, ReportTypeName}, {directions, NewDirections},
                        {evidence, Evidence}, {post_time, Time}, {whistle_platform_name, Platform}, {whistle_gameserver_no, ZoneId}, {whistle_channel_name, ChannelName}, {whistle_blower_id, Rid}, {whistle_blower_lvl, Lev}, {whistle_blower_name, Name}, {source, Source}, {notice_type, 1}, {extend, Extend}],
                    Body = game_lib:to_url_body_str(List),
                    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                        {ok, {_StatusLine, _Headers, RtnBody}} ->
                            case ejson:decode(RtnBody) of
                                {[{<<"success">>, true} | _]} when ReportType =:= 6 ->
                                    cluster_lib:cast(TargetSrvId, ?MODULE, face_report, [TarRoleId, TargetName, TargetVipLev, RoleId]),
                                    NRole = var:set_var(Role, day, ?var_day_face_report_role_id, [TarRoleId | ReportLists]),
                                    {ok, NRole};
                                {[{<<"success">>, true} | _]} ->
                                    cluster_lib:cast(TargetSrvId, say, silent, [TarRoleId, TargetName, TargetVipLev, RoleId]),
                                    NRole = var:set_var(Role, day, ?var_day_report_role_id, [TarRoleId | ReportLists]),
                                    {ok, NRole};
                                {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                                    {false, Msg};
                                _ ->
                                    ?ERR("ret==>~ts", [RtnBody]),
                                    {false, ?T("提交失败")}
                            end;
                        {error, _Reason} ->
                            ?ERR("反馈接口提交异常~w", [_Reason]),
                            {false, ?T("提交失败")};
                        Any ->
                            ?ERR("反馈接口提交异常~w", [Any]),
                            {false, ?T("提交失败")}
                    end;
                _ ->
                    {false, ?T("举报角色不存在")}
            end
    end.

%% 获取举报类型
get_report_type(1) -> ?T("昵称不雅");
get_report_type(2) -> ?T("骚扰骂");
get_report_type(3) -> ?T("广告刷屏");
get_report_type(4) -> ?T("色情暴力");
get_report_type(5) -> ?T("反动政治");
get_report_type(6) -> ?T("非法头像");
get_report_type(_) -> ?T("其他").

%% 校验是否满足条件举报
check_can_report([], _Role, _Cache) ->
    ok;
check_can_report([lev | Other], Role = #role{lev = Lev}, Cache) ->
    case Lev >= role_career_data:get_const(role_reported_lev_limit) of
        false ->
            {false, ?T("未达到举报等级要求")};
        _ ->
            check_can_report(Other, Role, Cache)
    end;
check_can_report([num | Other], Role, Cache = #{varL := VarL, id := TargetId}) ->
    case length(VarL) < role_career_data:get_const(role_reported_limit_count) of
        false ->
            {false, ?T("本日已达到举报上限")};
        _ ->
            case lists:member(TargetId, VarL) of
                true ->
                    {false, ?T("已举报该玩家，请勿重复操作")};
                _ ->
                    check_can_report(Other, Role, Cache)
            end
    end;
check_can_report([cd_time | Other], Role, Cache) ->
    case role_misc:check_cd(report_cd_time, ?minu_ms(1)) of
        false ->
            {false, ?T("举报过于频繁，请1分钟后再发送")};
        _ ->
            check_can_report(Other, Role, Cache)
    end.

%% @doc 头像举报处理
face_report(TargetId, _TargetName, _TargetLev, RoleId) ->
    NewL = 
    case ets:lookup(role_face_report, TargetId) of 
        [{TargetId, L}] ->
            [RoleId | lists:delete(RoleId, L)];
        _ ->
            [RoleId] 
    end,
    ets:insert(role_face_report, {TargetId, NewL}).
