%%----------------------------------------------------
% 公会相关处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_handle).
-export([
    push_base/1
    ,get_guild_log/1
    ,add_guild_log/5
    ,apply_add_guild_log/5
    ,del_guild_log/3
    ,apply_del_guild_log/3
    ,one_notice/3
    ,notice_offline/1
    ,send_mail/2
    ,create/2
    ,kick/2
    ,apply_kick/2
    ,quit/1
    ,apply_quit/2
    ,set_post/3
    ,apply_set_post/2
    ,apply_gm_set_post/2
    ,disband/1
    ,apply_disband/2
    ,set_sign/2
    ,apply_set_sign/2
    ,set_apply/4
    ,apply_set_apply/2
    ,recruit/1
    ,apply_recruit/2
    ,impeach/1
    ,apply_impeach/2
    ,apply_impeach_fail/1
    ,do_disband/2
    ,apply_rename/2
    ,rename/2
    ,donate/2
    ,apply_donate/2
    ,maintain/1
    ,reload_data/1
    ,zero_update/2
    ,five_update/1
    ,donate_box/2
    ,gm_set_leader_time/1
    ,ref_data/0
    ,ref_data/1
    ,apply_update_day_dun_time/2
    ,apply_update_day_war_time/1
    ,gm_apply_set_offtime/2
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("vip.hrl").
-include("say.hrl").

%% @doc 捐献时间5点修改为0点
-spec ref_data(#role{}) -> {ok, #role{}}.
ref_data() ->
    role_group:apply(world, {guild_handle, ref_data, []}).
ref_data(RoleT = #role{guild_bag = #guild_bag{id = GuildId}}) ->
    Role =
    case var:get_var(RoleT, five, ?var_day_five_guild_donate, []) of
        Temp = [_|_] ->
            Role1 = var:set_var(RoleT, five, ?var_day_five_guild_donate, []),
            var:set_var(Role1, day, ?var_day_day_guild_donate, Temp);
        _ ->
            RoleT
    end,
    Role2 =
        case var:get_var(Role, five, ?var_day_five_guild_donate_exp_box, {GuildId, []}) of
            {_, []} ->
                Role;
            {T1, T2} ->
                RoleT1 = var:set_var(Role, five, ?var_day_five_guild_donate_exp_box, {T1, []}),
                var:set_var(RoleT1, day, ?var_day_day_guild_donate_exp_box, {T1, T2})
        end,
    {ok, Role2}.


%% @doc 推送基本信息
-spec push_base(#role{}) -> ok.
push_base(RoleT = #role{guild_bag = #guild_bag{id = GuildId}}) ->
%%    DonateDayList = var:get_var(Role, five, ?var_day_five_guild_donate, []),
    {DonateDayList, RoleT2} = case var:get_var(RoleT, five, ?var_day_five_guild_donate, []) of
        Temp = [_|_] ->
            Role1 = var:set_var(RoleT, five, ?var_day_five_guild_donate, []),
            Role2 = var:set_var(Role1, day, ?var_day_day_guild_donate, Temp),
            {Temp, Role2};
        _ ->
            {var:get_var(RoleT, day, ?var_day_day_guild_donate, []), RoleT}
    end,
%%    {_, Boxes} = var:get_var(Role, five, ?var_day_five_guild_donate_exp_box, {GuildId, []}),
    {{_, Boxes}, Role} = case var:get_var(RoleT2, five, ?var_day_five_guild_donate_exp_box, {GuildId, []}) of
        {_, []} ->
            {var:get_var(RoleT2, day, ?var_day_day_guild_donate_exp_box, {GuildId, []}), RoleT2};
        {T1, T2} ->
            RoleTT1 = var:set_var(RoleT2, five, ?var_day_five_guild_donate_exp_box, {T1, []}),
            RoleTT2 = var:set_var(RoleTT1, day, ?var_day_day_guild_donate_exp_box, {T1, T2}),
            {{T1, T2}, RoleTT2}
    end,
    DonateExp = get_donate_exp(GuildId),
    DaySendNum = var:get_var(Role, day, ?var_day_guild_mem_red_packet_send, 0),
    DayRecvNum = guild_mem_red_packet:day_recv_num(Role),
    sys_conn:pack_send(13523, {DonateDayList, Boxes, DonateExp, DaySendNum, DayRecvNum}),
    ok.

%% @doc 获取公会日志
-spec get_guild_log(tuple()) -> {ok }.
get_guild_log(GuildId) ->
    #guild_log{list = LogList} = guild_lib:get_guild_log(GuildId),
    sys_conn:pack_send(13577, {LogList}),
    ok.

%% @doc 从第StartNum条开始，删Num条日志（最新的一条为第一条）
del_guild_log(Role = #role{guild_bag = #guild_bag{pid = GPid}}, StartNum, Num) when is_pid(GPid), is_integer(StartNum), is_integer(Num), StartNum > 0, Num>=0 ->
    guild:apply(async, GPid, {?MODULE, apply_del_guild_log, [StartNum, Num]}),
    {ok, Role};
del_guild_log(Role, _StartNum, _Num) ->
    ?ERR("参数错误！"),
    {ok, Role}.

apply_del_guild_log(#guild{id = GuildId}, StartNum, Num) ->
    GuildLog = #guild_log{list = Log} = guild_lib:get_guild_log(GuildId),
    {List, List1} = list_util:split(StartNum + Num - 1, Log),
    {List2, _} = list_util:split(StartNum - 1, List),
    NewList = List1 ++ List2,
    NewGuildLog = GuildLog#guild_log{list = NewList},
    d_ets_lib:save_ets(guild_log, NewGuildLog),
    ok.

%% @doc 新增日志
add_guild_log(RoleId, RoleName, GPid, Msg, Type) when is_pid(GPid) ->
    guild:apply(async, GPid, {?MODULE, apply_add_guild_log, [RoleId, RoleName, Msg, Type]}),
    ok;
add_guild_log(_RoleId, _RoleName, _GPid, _Msg, _Type) ->
    ok.

%% @doc 新增日志 公会进程处理
apply_add_guild_log(G = #guild{id = GuildId}, RoleId, RoleName, Msg, ?guild_dun_log) ->
    GuildLog = #guild_log{list = Log} = guild_lib:get_guild_log(GuildId),
    Now = date:unixtime(),
    case lists:filter(fun(#guild_log_info{role_id = Id, type = Type }) -> ((RoleId =:= Id) andalso (Type =:= ?guild_dun_log)) end, Log) of
        [#guild_log_info{time = Time} | _] when (Now - Time) < 600 ->
            ok;
        _ ->
            LogId = case Log of
                        [#guild_log_info{id = LogId1} | _] -> LogId1 + 1;
                        _ -> 1
                    end,
            NewLog = #guild_log_info{id = LogId, guild_id = GuildId, type = ?guild_dun_log, time = Now, role_id = RoleId, role_name = RoleName, msg = Msg},
            {NewList, _DelList} = list_util:split(30, [NewLog|Log]),
            NewGuildLog = GuildLog#guild_log{list = NewList},
            d_ets_lib:save_ets(guild_log, NewGuildLog),
            guild_member:pack_send(G, all, 13578, {[NewLog]}),
            ok
    end;
apply_add_guild_log(G = #guild{id = GuildId},RoleId, RoleName, Msg, Type) ->
    GuildLog = #guild_log{list = Log} = guild_lib:get_guild_log(GuildId),
    Now = date:unixtime(),
    LogId = case Log of
                [#guild_log_info{id = LogId1} | _] -> LogId1 + 1;
                _ -> 1
            end,
    NewLog = #guild_log_info{id = LogId, guild_id = GuildId, type = Type, time = Now, role_id = RoleId, role_name = RoleName, msg = Msg},
    {NewList, _DelList} = list_util:split(30, [NewLog|Log]),
    NewGuildLog = GuildLog#guild_log{list = NewList},
    d_ets_lib:save_ets(guild_log, NewGuildLog),
    guild_member:pack_send(G, all, 13578, {[NewLog]}),
    ok.

%% @doc 一键提醒
-spec one_notice(string(), integer(), list()) -> {true, string()}|{false, string()}.
one_notice(GuildId, Type, List) ->
    case guild_lib:info(by_id, GuildId) of
        {ok, #guild{members = Members}}->
            case do_one_notice(Type, List, Members) of
                true ->
                    {true, ?T("提醒成功")};
                false ->
                    {false, ?T("有非公会成员")}
            end;
        _ ->
            {false, ?T("找不到该公会")}
    end.

do_one_notice(_Type, [], _Members) ->
    true;
do_one_notice(Type, [RoleId | T], Members) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        #guild_member{online = ?true} ->  %% 在线玩家直接发送
            notice_type(RoleId, Type),
            do_one_notice(Type, T, Members);
        #guild_member{} -> %% 离线玩家存到ets里
            NoticeL = lookup_notice(RoleId),
            Now = date:unixtime(),
            NewNoticeL = lists:keystore(Type, 1, NoticeL, {Type, Now}),
            ets:insert(guild_notice, {RoleId, NewNoticeL, date:unixtime()}),
            do_one_notice(Type, T, Members);
        _ ->
            false
    end.

notice_type(RoleId, Type) ->
    case Type of
        ?guild_war_log ->
            notice_below:send(RoleId, guild_war);
        ?guild_donate_log ->
            notice_below:send(RoleId, guild);
        ?guild_dun_log ->
            notice_below:send(RoleId, guild_voyage);
        _ ->
            skip
    end.

%% 离线通知
-spec notice_offline(role_id()) -> ok.
notice_offline(RoleId) ->
    NoticeL = lookup_notice(RoleId),
    notice_offline(RoleId, date:unixtime(), NoticeL),
    catch ets:delete(guild_notice, RoleId),
    ok.
notice_offline(_RoleId, _Now, []) ->
    ok;
notice_offline(RoleId, Now, [{Type, Date} | Other]) ->
    case Now - Date > ?day_s of
        true -> %% 大于一天的消息就不发送了
            notice_offline(RoleId, Now, Other);
        _ ->
            notice_type(RoleId, Type),
            notice_offline(RoleId, Now, Other)
    end;
notice_offline(_RoleId, _Now, _Other) ->
    skip.

%% 获取类型
lookup_notice(RoleId) ->
    case catch ets:lookup(guild_notice, RoleId) of
        [{_, TypeL, _}] -> TypeL;
        _ -> []
    end.

apply_update_day_dun_time(Guild = #guild{members = Members}, Count) ->
    NMembers = [G#guild_member{day_dun_time = Count}|| G <- Members],
    {sync, Guild#guild{members = NMembers}}.

apply_update_day_war_time(Guild = #guild{id = Gid, members = Members}) ->
    NMembers = [G#guild_member{day_war_time = guild_war_lib:get_end_count(RoleId, Gid)}|| G = #guild_member{id = RoleId} <- Members],
    {sync, Guild#guild{members = NMembers}}.

%% @doc 创建公会
-spec create(#role{}, tuple()) -> {false, bitstring()} | {ok, #role{}}.
create(_Role, {<<"【"/utf8, _/binary>>, _Sign, _ApplyType, _ApplyLev, _ApplyPower}) ->
    {false, ?T("名字不合法")};
create(Role = #role{id = RoleId, name = Name, guild_bag = GuildBag = #guild_bag{id = {0,_}}}, {Gname0, Sign, ApplyType, ApplyLev, ApplyPower}) ->
    Gname = ?l2b([string_util:trim(?b2l(Gname0))]),
    case check_create_cond(Role, Gname, Sign) of
        true ->
            GL = [#loss{label = gold, val = guild_data:get_const(create_gold)}],
            case role_gain:do(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    {ok, M = #guild_member{join_time = Now}} = role_convert:do(guild_member, Role),
                    NewM = M#guild_member{post = ?guild_post_leader},
                    #guild_data{lev = GLev, num = MaxNum} = guild_data:get(1),
                    G = #guild{name = Gname, leader_id = RoleId, leader_name = Name, members = [NewM], lev = GLev
                              ,members_max = MaxNum, create_time = Now, sign = Sign, apply_type = ApplyType, apply_lev = ApplyLev, apply_power = ApplyPower},
                    TempInfo = {RoleId, {0,<<>>}},
                    case ets:insert_new(guild_member, TempInfo) of
                        true ->
                            case guild_mgr:call({create, G}) of
                                {ok, GPid, {Gid,GSrvId}} ->
                                    Role2 = Role1#role{guild_bag = GuildBag#guild_bag{id = {Gid,GSrvId}, pid = GPid, name = Gname, join_time = Now, lev = GLev, post = ?guild_post_leader}},
                                    NRole = guild_member:join_fire(Role2, create),
                                    {ok, Role3} = guild_member:set_lev(Role, NRole),
                                    Role4 = guild_dun_lib:reset_first(Role3),
                                    NewRole = role_trigger:fire(#r_evt_build_guild{cache = #{guild_name => Gname}}, Role4),
                                    sys_conn:pack_send(21320, {guild_dun_lib:get_award_info(NewRole)}),
                                    log:log_gain(GL, Role, NewRole, ?log_guild_create, util:fbin("创建公会:~ts", [Gname])),
                                    notice:broadcast(world, undefined, rumor, color:msg(?T("英明的~ts在今天，建立了公会~ts，诚邀各路冒险者加入！~ts"), [Role, {string, {rumor_guild, Gname}}, {href, {?click_type_guild_join, deep_green, [Gid,GSrvId], ?T("【我要加入】")}}])),
                                    {ok, NewRole};
                                {false, Reason} ->
                                    ets:delete_object(guild_member, TempInfo),
                                    {false, Reason};
                                _ ->
                                    ets:delete_object(guild_member, TempInfo),
                                    {false, ?T("创建失败")}
                            end;
                        _ ->
                            {false, ?T("检查到你已有公会信息")}
                    end
            end;
        {false, Msg} -> {false, Msg}

    end;
create(_Role, _Info) ->
    {false, ?T("当前已有公会")}.

%% @doc 修改公会名字
rename(_Role, <<"【"/utf8, _/binary>>) ->
    {false, ?T("名字不合法")};
rename(Role = #role{guild_bag = #guild_bag{id = GuildId, name = OldName, pid = GPid, post = Post}}, GName0) when is_pid(GPid)->
    case Post of
        ?guild_post_leader ->
            case guild_merge:is_merge(GuildId) of 
                false ->
                    GName = ?l2b([string_util:trim(?b2l(GName0))]),
                    NLen = string_util:string_width(GName),
                    case keyword:check(name, GName) of
                        false ->
                            {false, ?T("名字不合法")};
                        _ when NLen < 2 orelse NLen > 12 ->
                            {false, ?T("名字长度不对")};
                        true ->
                            case sys_env:get(sys_ban_rename, false) of
                                true ->
                                    {false, ?T("功能维护中，暂时关闭，请谅解")};
                                _ ->
                                    case OldName of
                                        <<"【"/utf8, _/binary>> ->
                                            case guild_mgr:call({rename, GPid, GName}) of
                                                ok ->
                                                    {ok, Role};
                                                {false, Msg} ->
                                                    {false, Msg}
                                            end;
                                        _ ->
                                            GL = [#loss{label = gold, val = guild_data:get_const(rename_gold)}],
                                            case role_gain:do(Role, GL) of
                                                {false, #loss{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role1} ->
                                                    log:log_gain(GL, Role, Role1, ?log_guild_rename, util:fbin("修改公会名字,旧名字:~w  新名字:~ts", [OldName, GName0])),
                                                    case guild_mgr:call({rename, GPid, GName}) of
                                                        ok ->
                                                            %% 修改排行榜里面的名字
                                                            {ok, Role1};
                                                        {false, Msg} ->
                                                            {false, Msg}
                                                    end
                                            end
                                    end
                            end
                    end;
                true ->
                    {false, ?T("公会合并申请中，不能改名")}
            end;
        _ -> {false, ?T("只有会长才能改名")}
    end;
rename(_Role, _GName) ->
    {false, ?T("你没有公会")}.

%% @doc 公会改名 公会进程处理
apply_rename(G = #guild{id = Gid, rename_time = LastTime}, NewName) ->
    Seconds = ?hour_s(guild_data:get_const(rename_time)),
    Now = date:unixtime(),
    case Now - LastTime of
        N when N > Seconds ->
            NewG = G#guild{name = NewName, rename_time = Now},
            guild_member:mems_apply(NewG, all, {guild_member, set, [{set_name, Gid, NewName}]}),
            guild_member:pack_send(G, all, 13518, {NewG, -1}),
            log_http:guild_sync(NewG),
            {sync, ok, NewG};
        N1 ->
            RemainS = Seconds - N1,
            Msg = case RemainS div 3600 of
                0 ->
                    case RemainS div 60 of
                        0 ->
                            util:format_ex(?T("~w秒"),[RemainS]);
                        M ->
                            util:format_ex(?T("~w分钟"),[M])
                    end;
                H ->
                    util:format_ex(?T("~w小时"),[H])
            end,
            {ok, {false, util:format_ex(?T("距离下次改名时间还差~s"),[Msg])}}
    end.


%% @doc 公会踢人
-spec kick(#role{}, role_id()) -> {false, bitstring()} | ok.
kick(#role{id = RoleId}, RoleId) ->
    {false, ?T("不能踢除自己")};
kick(Role = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{id = _Gid, pid = GPid}}, TarRoleId) when is_pid(GPid) ->
    case guild_member:check_post(Role, kick_member) of
        {false, Reason} ->
            {false, Reason};
        true ->
            guild:apply(async, GPid, {?MODULE, apply_kick, [{RoleId, RolePid, TarRoleId}]}),
            ok
    end;
kick(_Role, _TarRoleId) ->
    {false, ?T("你没有公会")}.

%% @doc 公会踢人 公会进程处理
-spec apply_kick(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_kick(G = #guild{members = Members, name = _GuildName, day_var = DayVar}, {RoleId, RolePid, TarRoleId}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        #guild_member{post = Post, name = _Name} ->
            KickNum = list_util:keyfind(?g_day_var_kick, DayVar, 0),
            KickMax = guild_data:get_const(remove_limit),
            GoldKickMax = guild_data:get_const(gold_donate_remove_limit),
            GoldKickNum = list_util:keyfind(?g_day_var_kick_gold, DayVar, 0),
            case lists:keyfind(TarRoleId, #guild_member.id, Members) of
                #guild_member{post = TarPost} when TarPost =< Post ->
                    notice:alert({role_pid, RolePid}, ?T("不能踢除权限比自己高或和自己相同的成员")),
                    ok;
                #guild_member{} when KickNum >= KickMax ->
                    notice:alert({role_pid, RolePid}, ?T("今日已达每日移除成员上限，不可再移出")),
                    ok;
                #guild_member{day_donate_type = DayDonateType} when GoldKickNum >= GoldKickMax andalso DayDonateType >= 2 ->
                    notice:alert({role_pid, RolePid}, ?T("该成员对公会作出较大贡献，暂不可将其移出出公会")),
                    ok;
                M = #guild_member{pid = TarRolePid, name = TarName, day_donate_type = DayDonateType} ->
                    DayVar1 = lists:keystore(?g_day_var_kick, 1, DayVar, {?g_day_var_kick, KickNum + 1}),
                    DayVar2 = 
                    case DayDonateType >= 2 of 
                        true -> lists:keystore(?g_day_var_kick_gold, 1, DayVar1, {?g_day_var_kick_gold, GoldKickNum + 1});
                        _ -> DayVar1 
                    end,
                    NewMembers = lists:keydelete(TarRoleId, #guild_member.id, Members),
                    NewG = G#guild{members = NewMembers, members_num = length(NewMembers), day_var = DayVar2},
                    guild_member:del(TarRoleId),
                    role:apply(async, TarRolePid, {guild_member, set, [{quit, kick}]}),
                    mail:send(TarRoleId, {?T("公会脱离"), color:msg(?T("由于志向不合，您已被会长请出公会，首次被动退会可立即再次加入新的公会，此后再次换公会需24小时冷却时间，请慎重选择合适的公会哦！"), []), [], [], ?mail_remark_guild_kick}),
                    notice:broadcast(guild, NewMembers, sys_guild, color:msg(?T("很遗憾，冒险家~ts被移除出公会，让我们怀念他"), [{name, TarRoleId, TarName}])),
                    guild_member:pack_send(G, all, 13542, {2, [M]}),
                    guild_member:pack_send(G, all, 13518, {NewG, -1}),
                    %% ets:insert(guild_member_quit, {TarRoleId, date:unixtime()}),
                    notice:alert({role_pid, RolePid}, util:fbin(?T("成功将~ts踢出公会"), [TarName])),
                    log_http:guild_sync(NewG),
                    {sync, NewG};
                _ ->
                    notice:alert({role_pid, RolePid}, ?T("对方不是本公会成员")),
                    ok
            end;
        _ ->
            ok
    end.

%% @doc 退出公会处理
-spec quit(#role{}) -> ok | {false, bitstring()} | ok.
quit(#role{guild_bag = #guild_bag{post = ?guild_post_leader}}) ->
    {false, ?T("会长不能直接退出公会")};
quit(#role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{id = _Gid, pid = GPid}}) when is_pid(GPid) ->
    guild:apply(async, GPid, {?MODULE, apply_quit, [{RoleId, RolePid}]}),
    ok;
quit(_Role) ->
    {false, ?T("你没有公会")}.

%% @doc 退出公会回调 公会进程处理
-spec apply_quit(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_quit(G = #guild{members = Members}, {RoleId, RolePid}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        #guild_member{post = ?guild_post_leader} ->
            ok;
        M = #guild_member{} ->
            NewMembers = lists:keydelete(RoleId, #guild_member.id, Members),
            NewG = G#guild{members = NewMembers, members_num = length(NewMembers)},
            guild_member:del(RoleId),
            var:set_role_var(RoleId, other, ?var_role_var_worship_guild_dun, 0),
            role:apply(async, RolePid, {guild_member, set, [{quit, quit}]}),
            guild_member:pack_send(NewG, all, 13542, {2, [M]}),
            guild_member:pack_send(NewG, all, 13518, {NewG, -1}),
            log_http:guild_sync(NewG),
            {sync, NewG};
        _ ->
            ok
    end.

%% @doc 设置职位
-spec set_post(#role{}, role_id(), pos_integer()) -> ok | {false, bitstring()}.
set_post(#role{id = RoleId}, RoleId, _Post) ->
    {false, ?T("不能设置自己")};
set_post(#role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{pid = GPid, post = TarPost}}, TarRoleId, TarPost = ?guild_post_leader) when is_pid(GPid) ->
    guild:apply(async, GPid, {?MODULE, apply_set_post, [{RoleId, RolePid, TarRoleId, TarPost}]}),
    ok;
set_post(#role{guild_bag = #guild_bag{post = Post}}, _TarRoleId, TarPost) when Post >= TarPost ->
    {false, ?T("只能设置目标职位比自己职位低")};
set_post(Role = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{pid = GPid}}, TarRoleId, TarPost) when is_pid(GPid) ->
    case guild_member:check_post(Role, recall_position) of
        {false, Reason} ->
            {false, Reason};
        true ->
            case guild_data:get_position(TarPost) of
                #guild_position{} ->
                    guild:apply(async, GPid, {?MODULE, apply_set_post, [{RoleId, RolePid, TarRoleId, TarPost}]}),
                    ok;
                _ ->
                    {false, ?T("相关职位不存在")}
            end
    end;
set_post(_Role, _TarRoleId, _Post) ->
    {false, ?T("你没有公会")}.

%% @doc 设置职位 公会进程
-spec apply_set_post(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_set_post(G = #guild{id = GuildId, pid = GPid, members = Members, lev = GLev, create_time = CreateTime}, {RoleId, RolePid, TarRoleId, TarPost}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        LM = #guild_member{post = Post, name = Name} ->
            #guild_position{name = PostName} = guild_data:get_position(TarPost),
            case lists:keyfind(TarRoleId, #guild_member.id, Members) of
                #guild_member{post = TarPost} ->
                    ok;
                M = #guild_member{pid = MemPid, post = MemPost, name = TarName, online = TarOnline, login_time = TarLoginTime} when Post =:= TarPost andalso TarPost =:= ?guild_post_leader -> %% 转让会长
                    Now = date:unixtime(),
                    DiffTime = CreateTime + ?hour_s(guild_data:get_const(transfer_time_condition)) - Now,
                    case DiffTime > 0 of
                        true ->
                            notice:alert({role_pid, RolePid}, util:fbin(?T("公会创建后~w小时后才能转让会长，还需等待~ts"), [guild_data:get_const(transfer_time_condition), format:sec(DiffTime)])),
                            ok;
                        false ->
                            NewLM = LM#guild_member{post = MemPost},
                            NewM = M#guild_member{post = TarPost},
                            Members1 = lists:keyreplace(RoleId, #guild_member.id, Members, NewLM),
                            NewMembers = lists:keyreplace(TarRoleId, #guild_member.id, Members1, NewM),
                            NewG = G#guild{members = NewMembers, leader_id = TarRoleId, leader_name = TarName},
                            role:apply(async, RolePid, {guild_member, set, [{set_post, GuildId, MemPost}]}),
                            role:apply(async, MemPid, {guild_member, set, [{set_post, GuildId, TarPost}]}),
                            guild_member:pack_send(G, all, 13542, {0, [NewLM, NewM]}),
                            notice:broadcast(guild, Members, sys_guild, color:msg(?T("“你是要继承我意志的男人！”，~ts将会长位置转让给~ts，大家见证了新会长的诞生！"), [{name,RoleId,Name},{name,TarRoleId,TarName}])),
                            MsgLog1 = util:fbin(?T("~ts被任命为公会会长"), [TarName]),
                            add_guild_log(RoleId, TarName, GPid, MsgLog1, ?guild_oth_log),
                            guild_member:pack_send(G, all, 13518, {NewG, -1}),
                            notice:alert({role_pid, RolePid}, util:fbin(?T("任命~ts为~ts成功"), [TarName, PostName])),
                            case TarOnline of
                                ?true ->
                                    [];
                                _ ->    %% 新会长不在线，设置邮件定时器
                                    guild:set_timer(vice_leader_mail, TarLoginTime, TarName, TarRoleId, 1),
                                    guild:set_timer(normal_mail, TarLoginTime, TarName, TarRoleId, 2)
                            end,
                            guild_lib:switch_leader(NewG),
                            log_http:guild_sync(NewG),
                            {sync, NewG} 
                    end;
                #guild_member{post = MemPost} when MemPost =< Post orelse TarPost =< Post ->
                    notice:alert({role_pid, RolePid}, ?T("只能操作职位比自己低的成员")),
                    ok;
                M = #guild_member{post = MemPost, pid = MemPid, name = TarName} ->
                    PostMax = guild_data:get_position_num({TarPost, GLev}),
                    PostNum = length([1 || #guild_member{post = P} <- Members, P =:= TarPost]),
                    case PostNum < PostMax  of
                        true ->
                            NewM = M#guild_member{post = TarPost},
                            NewMembers = lists:keyreplace(TarRoleId, #guild_member.id, Members, NewM),
                            NewG = G#guild{members = NewMembers},
                            role:apply(async, MemPid, {guild_member, set, [{set_post, GuildId, TarPost}]}),
                            guild_member:pack_send(G, all, 13542, {0, [NewM]}),
                            notice:alert({role_pid, RolePid}, util:fbin(?T("任命~ts为~ts成功"), [TarName, PostName])),
                            case {MemPost, TarPost} of
                                {?guild_post_vice_leader, ?guild_post_normal} ->
                                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("~ts经过沉重的思考，怀着悲痛的心情将~ts的副会长职务撤销。"), [{name,RoleId,Name},{name,TarRoleId,TarName}])),
                                    MsgLog2 = util:fbin(?T("被免去了副会长职务"), []),
                                    add_guild_log(RoleId, TarName, GPid, MsgLog2, ?guild_oth_log);
                                {?guild_post_normal, ?guild_post_vice_leader} ->
                                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("号外号外！经过一番严肃决定，~ts被任命为副会长，让我们祝贺他！"), [{name,TarRoleId,TarName}])),
                                    MsgLog3 = util:fbin(?T("被任命为副会长"), []),
                                    add_guild_log(RoleId, TarName, GPid, MsgLog3, ?guild_oth_log);
                                _ -> skip
                            end,
                            {sync, NewG};
                        _ ->
                            notice:alert({role_pid, RolePid}, ?T("该职位人数已达上限")),
                            ok
                    end;
                _ ->
                    notice:alert({role_pid, RolePid}, ?T("公会没有这个成员")),
                    ok
            end;
        _ ->
            ok
    end.

%% @doc GM设置职位 公会进程
-spec apply_gm_set_post(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_gm_set_post(G = #guild{id = GuildId, members = Members, lev = GLev}, {TarRoleId, TarPost, _Msg}) ->
    case lists:keyfind(?guild_post_leader, #guild_member.post, Members) of
        LM = #guild_member{id = RoleId, pid = RolePid, post = Post, name = _Name} ->
            #guild_position{name = _PostName} = guild_data:get_position(TarPost),
            case lists:keyfind(TarRoleId, #guild_member.id, Members) of
                #guild_member{post = TarPost} ->
                    {ok, {ok, ?T("设置成功")}};
                M = #guild_member{pid = MemPid, post = MemPost, name = TarName} when Post =:= TarPost andalso TarPost =:= ?guild_post_leader -> %% 转让会长
                    NewLM = LM#guild_member{post = MemPost},
                    NewM = M#guild_member{post = TarPost},
                    Members1 = lists:keyreplace(RoleId, #guild_member.id, Members, NewLM),
                    NewMembers = lists:keyreplace(TarRoleId, #guild_member.id, Members1, NewM),
                    NewG = G#guild{members = NewMembers, leader_id = TarRoleId, leader_name = TarName},
                    role:apply(async, RolePid, {guild_member, set, [{set_post, GuildId, MemPost}]}),
                    role:apply(async, MemPid, {guild_member, set, [{set_post, GuildId, TarPost}]}),
                    guild_member:pack_send(G, all, 13542, {0, [NewLM, NewM]}),
                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("重大消息，GM将会长职务转让给了~ts"), [{name,TarRoleId,TarName}])),
                    guild_member:pack_send(G, all, 13518, {NewG, -1}),
                    guild_lib:switch_leader(NewG),
                    log_http:guild_sync(NewG),
                    {sync, {ok, ?T("设置成功")}, NewG};
                M = #guild_member{post = MemPost, pid = MemPid, name = TarName} ->
                    PostMax = guild_data:get_position_num({TarPost, GLev}),
                    PostNum = length([1 || #guild_member{post = P} <- Members, P =:= TarPost]),
                    case PostNum < PostMax of
                        true ->
                            NewM = M#guild_member{post = TarPost},
                            NewMembers = lists:keyreplace(TarRoleId, #guild_member.id, Members, NewM),
                            NewG = G#guild{members = NewMembers},
                            role:apply(async, MemPid, {guild_member, set, [{set_post, GuildId, TarPost}]}),
                            guild_member:pack_send(G, all, 13542, {0, [NewM]}),
                            case {MemPost, TarPost} of
                                {?guild_post_vice_leader, ?guild_post_normal} ->
                                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("GM撤销了~ts的副会长职务"), [{name,TarRoleId,TarName}]));
                                {?guild_post_normal, ?guild_post_vice_leader} ->
                                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("重大消息，GM任命~ts为副会长"), [{name,TarRoleId,TarName}]));
                                _ -> skip
                            end,
                            {sync, {ok, ?T("设置成功")}, NewG};
                        _ ->
                            {ok, {false, ?T("职位人数已满")}}
                    end;
                _ ->
                    {ok, {false, ?T("玩家不在公会中")}}
            end;
        _ ->
            {ok, {false, ?T("设置失败")}}
    end.


%% @doc 解散公会
-spec disband(#role{}) -> ok | {false, bitstring()}.
disband(#role{guild_bag = #guild_bag{pid = GPid, post = ?guild_post_leader}, id = RoleId, pid = RolePid}) when is_pid(GPid) ->
    guild:apply(async, GPid, {?MODULE, apply_disband, [{RoleId, RolePid}]}),
    ok;
disband(_Role) ->
    {false, ?T("你不是会长")}.

%% @doc 解散公会
-spec apply_disband(#guild{}, tuple()) -> ok | {stop, normal, #guild{}}.
apply_disband(#guild{lev = Lev, members_num = MemNum}, {_, RolePid}) when Lev >= 5 andalso MemNum > 2 ->
    notice:alert({role_pid, RolePid}, ?T("公会太高级，不能直接解散")),
    ok;
apply_disband(G = #guild{leader_id = RoleId}, {RoleId, RolePid}) ->
    case do_disband(G, leader) of
        {ok, NewG} -> {stop, normal, NewG};
        {false, Reason} ->
            notice:alert({role_pid, RolePid}, Reason),
            ok
    end;
apply_disband(_, _) ->
    ok.

%% @doc 角色公会处理
-spec do_disband(#guild{}, leader | sys) -> {ok, #guild{}} | {false, bitstring()}.
do_disband(G = #guild{id = GuildId, name = Gname, members = Members, leader_id = LeaderId, leader_name = LeaderName}, Flag) ->
    case check_disband(G) of 
        true ->
            ?INFO("公会[~w,~ts]解散处理:~w", [GuildId, Gname, Flag]),
            Now = date:unixtime(),
            Fun = fun(#guild_member{pid = MemPid, id = MemId}) ->
                          guild_member:del(MemId),
                          case Flag of 
                              leader ->
                                  case MemId =:= LeaderId of
                                      true ->   %% 会长执行
                                          role:apply(async, MemPid, {guild_member, set, [{quit, leader_disband}]});
                                      _ ->
                                          role:apply(async, MemPid, {guild_member, set, [{quit, disband}]})
                                  end,
                                  ets:insert(guild_member_quit, {MemId, Now}),
                                  mail:send(MemId, {?T("公会解散"), color:msg(?T("青山不改，绿水长流！会长~ts解散了公会！"), [{name, LeaderId, LeaderName}]), [], [], ?mail_remark_guild_disband});
                              sys -> 
                                  role:apply(async, MemPid, {guild_member, set, [{quit, sys_kick}]}),
                                  ets:insert(guild_member_quit, {MemId, 0}),
                                  mail:send(MemId, {?T("公会解散"),?T("因公会维护经验不足，自动解散"), [], [], ?mail_remark_guild_disband});
                              _ -> 
                                  role:apply(async, MemPid, {guild_member, set, [{quit, disband}]})
                          end
                  end,
            [Fun(M) || M <- Members],
            guild_rank:exit_rank(GuildId),
            ets:delete(guild_list, GuildId),
            dets:delete(guild_list, GuildId),
            guild_dun:close(GuildId),
            guild_mem_red_packet:disband(GuildId),
            log_http:guild_sync(G#guild{members_num = 0}),
            {ok, G};
        {false, Reason} ->
            {false, Reason}
    end.
check_disband(#guild{id = GuildId}) ->
    case guild_merge:is_merge(GuildId) of 
        false ->
            true;
        _ ->
            {false, ?T("申请公会合并中，不能解散")}
    end.

%% @doc 修改宣言
-spec set_sign(#role{}, Sign::bitstring()) -> ok | {false, bitstring()}.
set_sign(_Role, Sign) when byte_size(Sign) > 300 ->
    {false, ?T("内容太长")};
set_sign(Role = #role{pid = RolePid, id = RoleId, name = Name, lev = Lev, m_vip = #m_vip{lev = VipLev}, guild_bag = #guild_bag{pid = GPid}}, Sign) when is_pid(GPid) ->
    Now = date:unixtime(),
    case var:get_var(Role, other, ?var_other_emulator_guild_flag, 0) of
        Time when Time >= Now andalso Lev < 60 andalso VipLev < 4 ->
            ok;
        _ ->
            case guild_member:check_post(Role, set_sign) of
                {false, Reason} ->
                    {false, Reason};
                true ->
                    case sys_env:get(sys_ban_rename, false) of
                        true ->
                            {false, ?T("功能维护中，暂时关闭，请谅解")};
                        _ ->
                            case keyword:check(base, Sign) of
                                true ->
                                    guild:apply(async, GPid, {?MODULE, apply_set_sign, [{RoleId, Name, RolePid, Sign}]}),
                                    ok;
                                _ ->
                                    {false, ?T("内容违法")}
                            end
                    end
            end
    end;
set_sign(_Role, _Sign) ->
    {false, ?T("你没有公会")}.

%% @doc 宣言修改回调 公会进程处理
-spec apply_set_sign(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_set_sign(Guild = #guild{lock_time = 0}, {RoleId, Name, RolePid, Sign}) ->
    NewGuild = Guild#guild{sign = Sign},
    role:pack_send(proxy, RolePid, 13518, {NewGuild, -1}),
    notice:broadcast(guild, Guild, sys_guild, color:msg(?T("~ts坐在马桶上经过严肃的思考后，一拍大腿，将公会公告修改为：~ts。"), [{name, RoleId, Name}, {binary,Sign}])),
    notice:alert({role_pid, RolePid}, ?T("修改宣言成功")),
    guild:update_element(NewGuild, [#guild.sign]),
    log_http:guild_sync(NewGuild),
    {nosync, NewGuild};
apply_set_sign(_Guild, {_RoleId, _Name, RolePid, _Sign}) ->
    notice:alert({role_pid, RolePid}, ?T("公会被锁定，请联系GM")),
    ok.

%% @doc 设置申请条件
-spec set_apply(#role{}, 0..1, non_neg_integer(), non_neg_integer()) -> ok | {false, bitstring()}.
set_apply(Role = #role{pid = RolePid, guild_bag = #guild_bag{pid = GPid}}, ApplyType, ApplyLev, ApplyPower) when is_pid(GPid) ->
    case guild_member:check_post(Role, set_apply) of 
        {false, Reason} ->
            {false, Reason};
        true ->
            guild:apply(async, GPid, {?MODULE, apply_set_apply, [{RolePid, ApplyType, ApplyLev, ApplyPower}]}),
            ok 
    end;
set_apply(_Role, _, _, _) ->
    {false, ?T("你没有公会")}.

%% @doc 设置申请条件 公会进程处理
-spec apply_set_apply(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_set_apply(Guild, {RolePid, ApplyType, ApplyLev, ApplyPower}) ->
    NewGuild = Guild#guild{apply_type = ApplyType, apply_lev = ApplyLev, apply_power = ApplyPower},
    guild:update_element(NewGuild, [#guild.apply_type, #guild.apply_lev, #guild.apply_power]),
    guild_member:pack_send(NewGuild, all, 13518, {NewGuild, -1}),
    guild_rank:in_rank(NewGuild),
    notice:alert({role_pid, RolePid}, ?T("更改设置成功")),
    {nosync, NewGuild}.

%% @doc 招募
-spec recruit(#role{}) -> {ok, #role{}} | {false, bitstring()}.
recruit(Role = #role{guild_bag = #guild_bag{id = Gid, pid = GPid}}) when is_pid(GPid) ->
    case guild_member:check_post(Role, recruit) of 
        {false, Reason} ->
            {false, Reason};
        true ->
            case role_misc:check_cd_with_end_time(guild_recruit, 180000) of
%%                false ->
%%                    {false, ?T("操作过于频繁")};
                {false, EndTime} ->
                    {false, util:fbin(?T("操作过于频繁，~w秒后可招募"), [EndTime])};
                _ ->
                    Ret = 
                    case guild_lib:elem(Gid, #guild.recruit_num) of 
                        {ok, 0} -> {ok, Role};
                        {ok, Num} ->
                            CostVal = guild_data:get_const(recruit_cost),
                            LimitNum = guild_data:get_const(recruit_limit),
                            case Num >= LimitNum of
                                true ->
                                    {false, ?T("招募次数已达上限")};
                                _ ->
                                    role_gain:do(Role, [#loss{label = gold, val = CostVal}])
                            end;
                        _ -> {false, ?T("系统繁忙")}
                    end,
                    case Ret of 
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, Reason} ->
                            {false, Reason};
                        {ok, NRole} ->
                            log:log_assets(gold, Role, NRole, ?log_guild_recruit, util:fbin("发招募广告", [])),
                            {SayInfo, _, _, _, _} = say:pack_speak(Role, {?say_channel_world, 1, <<>>}),
                            guild:apply(async, GPid, {?MODULE, apply_recruit, [{SayInfo}]}),
                            log:save(join, {NRole, ?LS("功能玩法"), ?LS("公会发布招募")}),
                            {ok, NRole}
                    end 
            end
    end;
recruit(_Role) ->
    {false, ?T("你没有公会")}.

%% @doc 招募广告
-spec apply_recruit(#guild{}, tuple()) -> {nosync, #guild{}}.
apply_recruit(Guild = #guild{id = {Gid, GSrvId}, lev = GLev, name = Gname, apply_lev = ApplyLev, recruit_num = RecruitNum, apply_power = ApplyPower}, {SayInfo}) ->
    NewGuild = Guild#guild{recruit_num = RecruitNum + 1},
    guild:update_element(NewGuild, [#guild.recruit_num]),
    guild_member:pack_send(NewGuild, all, 13518, {NewGuild, -1}),
    Msg = color:msg(?T("~ts级公会~ts正在招募成员，诚邀各位冒险者加入！（申请等级~ts级以上）（申请战力~ts以上）~ts"), [{string, {orange, GLev}}, {string, {rumor_guild, Gname}}, {string, {orange, ApplyLev}}, {string, {orange, ApplyPower}},{href, {?click_type_guild_join, deep_green, [Gid,GSrvId], ?T("【我要加入】")}}]),
    Data = {SayInfo, ?say_channel_world, 0, Msg, date:unixtime()},
    role_group:pack_send(world, 12761, Data),
    notice:broadcast(world, undefined, rumor, Msg),
    {nosync, NewGuild}.

%% @doc 弹劾会长
-spec impeach(#role{}) -> {false, bitstring()} | {ok, #role{}}.
impeach(#role{guild_bag = #guild_bag{post = ?guild_post_leader}}) ->
    {false, ?T("你已经是会长了")};
impeach(Role = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{id = Gid, pid = GPid}}) when is_pid(GPid) ->
    Loss = guild_data:get_const(impeach_gold),
    GL = format:val_to_loss(Loss, guild_impeach),
    case role_gain:do(Role, GL) of
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {ok, NRole} ->
            case guild_lib:info(by_id, Gid) of
                {ok, #guild{leader_id = LeaderId, members = Members}} ->
                    Now = date:unixtime(),
                    MyPost = case lists:keyfind(RoleId, #guild_member.id, Members) of
                               #guild_member{post = Post} ->
                                   Post;
                               _ ->
                                   ?guild_post_normal
                           end,
                    Day = case MyPost of
                              ?guild_post_vice_leader ->
                                  guild_data:get_const(impeach_offline_day1);
                              _ ->
                                  guild_data:get_const(impeach_offline_day2)
                          end,
                    case lists:keyfind(LeaderId, #guild_member.id, Members) of 
                        #guild_member{login_time = LoginTime, online = Online} when Now - LoginTime < ?day_s(Day) orelse Online =:= ?true ->
                            {false, util:fbin(?T("会长需要下线~w天以上才能弹劾"), [Day])};
                        #guild_member{name = LeaderName} ->
                            case role_misc:check_cd(guild_impeach, 10000) of 
                                false ->
                                    {false, ?T("操作过频繁")};
                                _ ->
                                    log:log_gain(GL, Role, NRole, ?log_guild_impeach, util:fbin("会长:~ts", [LeaderName])),
                                    guild:apply(async, GPid, {?MODULE, apply_impeach, [{RoleId, RolePid, LeaderId, Now}]}),
                                    {ok, NRole} 
                            end;
                        _ ->
                            {false, ?T("获取会长信息失败")}
                    end;
                _ ->
                    {false, ?T("获取公会数据失败")}
            end
    end;
impeach(_Role) ->
    {false, ?T("你没有公会")}.

%% gm设会长离线天数
gm_apply_set_offtime(G = #guild{leader_id = LeaderId, members = Members},{Day}) ->
    Now = date:unixtime(),
    case lists:keyfind(LeaderId, #guild_member.id, Members) of
        M = #guild_member{post = ?guild_post_leader, online = ?false} ->
            NewM = M#guild_member{login_time = Now - ?day_s(Day)},
            Members1 = lists:keyreplace(LeaderId, #guild_member.id, Members, NewM),
            NewG = G#guild{members = Members1},
            guild_member:pack_send(G, all, 13542, {0, [NewM]}),
            guild_member:pack_send(G, all, 13518, {NewG, -1}),
            log_http:guild_sync(NewG),
            {sync, NewG};
        _ ->
            ok
    end.

%% 弹劾处理
-spec apply_impeach(#guild{}, tuple()) -> {ok, #guild{}}.
apply_impeach(G = #guild{id = GuildId, name = GName, leader_id = LeaderId, members = Members}, {RoleId, RolePid, LeaderId, Now}) ->
    MyPost = case lists:keyfind(RoleId, #guild_member.id, Members) of
                 #guild_member{post = Post} ->
                     Post;
                 _ ->
                     ?guild_post_normal
             end,
    Day = case MyPost of
              ?guild_post_vice_leader ->
                  guild_data:get_const(impeach_offline_day1);
              _ ->
                  guild_data:get_const(impeach_offline_day2)
          end,
    case lists:keyfind(LeaderId, #guild_member.id, Members) of 
        LM = #guild_member{login_time = LoginTime, post = TarPost, name = LeaderName, online = ?false} when Now - LoginTime >= ?day_s(Day) ->
            case lists:keyfind(RoleId, #guild_member.id, Members) of 
                M = #guild_member{post = MemPost, name = Name} ->
                    NewLM = LM#guild_member{post = MemPost},
                    NewM = M#guild_member{post = TarPost},
                    Members1 = lists:keyreplace(LeaderId, #guild_member.id, Members, NewLM),
                    NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members1, NewM),
                    NewG = G#guild{members = NewMembers, leader_id = RoleId, leader_name = Name},
                    role:apply(async, RolePid, {guild_member, set, [{set_post, GuildId, TarPost}]}),
                    guild_member:pack_send(G, all, 13542, {0, [NewLM, NewM]}),
                    notice:broadcast(guild, Members, sys_guild, color:msg(?T("号外号外！~ts弹劾了决心归隐田园的原会长~ts,成为了新的会长，大家见证了这神圣庄严的一刻！一个新时代的诞生！鼓掌！干杯！ヾ(*≧∇≦)〃"), [{name,RoleId,Name}, {name,LeaderId,LeaderName}])),

                    Content = color:msg(?T("由于您的不在线时长超过~ts天，您在公会[~ts]中的会长位置已被~ts玩家接替。"), [{string, {red, Day}},
                        {string, {blue, GName}}, {name,RoleId,Name}]),
                    Mail = {?T("会长被弹劾通知"), Content, [], [], ?LS("会长被弹劾通知"), ?day_s + date:unixtime()},
                    mail:send(LeaderId, Mail),
    
                    Content1 = color:msg(?T("亲爱的冒险者大人，您公会的~ts弹劾原会长~ts成功，成为新的公会会长。"), [{name,RoleId,Name}, {name,LeaderId,LeaderName}]),
                    Mail1 = {?T("公会通知"), Content1, [], [], ?LS("公会通知"), ?day_s + date:unixtime()},
                    MembersId = [MId || #guild_member{id = MId} <- Members, MId =/= LeaderId],
                    mail:send(MembersId, Mail1),
                    
                    guild_member:pack_send(G, all, 13518, {NewG, -1}),
                    notice:alert({role_pid, RolePid}, util:fbin(?T("您成功弹劾会长，并成为新任会长"), [])),
                    guild_lib:switch_leader(NewG),
                    log_http:guild_sync(NewG),
                    {sync, NewG};
                _ ->
                    role:apply(async, RolePid, {?MODULE, apply_impeach_fail, []}),
                    ok 
            end;
        _ ->
            role:apply(async, RolePid, {?MODULE, apply_impeach_fail, []}),
            ok 
    end;
apply_impeach(_G, {_RoleId, RolePid, _LeaderId, _Now}) ->
    role:apply(async, RolePid, {?MODULE, apply_impeach_fail, []}),
    ok.

%% @doc 弹劾失败处理
-spec apply_impeach_fail(#role{}) -> {ok, #role{}}.
apply_impeach_fail(Role) ->
    GL = [#gain{label = gold, val = guild_data:get_const(impeach_gold)}],
    case role_gain:do(Role, GL) of
        {ok, NRole} ->
            log:log_gain(GL, Role, NRole, ?log_guild_impeach, util:fbin("弹劾失败", [])),
            notice:alert(?T("弹劾失败")),
            {ok, NRole};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            {ok, Role}
    end.

%% @doc 公会捐献
-spec donate(#role{}, non_neg_integer()) -> {false, bitstring()} | {ok, #role{}}.
donate(RoleT = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{pid = GPid}}, Type) when is_pid(GPid) ->
    {DonateDayList, Role} = case var:get_var(RoleT, five, ?var_day_five_guild_donate, []) of
                                Temp = [_|_] ->
                                    RoleT1 = var:set_var(RoleT, five, ?var_day_five_guild_donate, []),
                                    RoleT2 = var:set_var(RoleT1, day, ?var_day_day_guild_donate, Temp),
                                    {Temp, RoleT2};
                                _ ->
                                    {var:get_var(RoleT, day, ?var_day_day_guild_donate, []), RoleT}
                            end,
    DayN = lists:sum([N || {_, N} <- DonateDayList]),
    DayMaxN = 1,
    case guild_data:get_donate(Type) of
        _ when DayN >= DayMaxN ->
            {false, ?T("今天捐献次数已达上限")};
        #{loss := Loss, gain := Rewards = [_ | _], name:= Name} ->
            LossL = format:val_to_loss(Loss, guild_donate),
            Fun = fun(GainCfg = {GainLabel, ValCfg}, Ret) ->
                          if
                              GainLabel =:= ?assets_guild_exp -> % 公会经验
                                  Val = maps:get(guild_exp, Ret, 0),
                                  Ret#{guild_exp => Val + ValCfg};
                              GainLabel =:= ?assets_guild -> % 贡献
                                  GainL = maps:get(gain_list, Ret, []),
                                  Val = maps:get(guild, Ret, 0),
                                  Ret#{guild => Val + ValCfg, gain_list => [GainCfg | GainL]};
                              true ->
                                  GainL = maps:get(gain_list, Ret, []),
                                  Ret#{gain_list => [GainCfg | GainL]}
                          end
                  end,
            RewardMap = lists:foldl(Fun, #{}, Rewards),
            GainValL = maps:get(gain_list, RewardMap, []),
            GL = LossL ++ format:val_to_gain(GainValL, guild_donate),
            ?DEBUG("[~ts]进行公会[Type:~w]捐献:~w", [Role#role.name, Type, GL]),
            case role_gain:do_notice(Role, GL) of
                {ok, Role1} ->
%%                    NRole = var:set_list_val(Role1, five, ?var_day_five_guild_donate, Type, DayN + 1),
                    NRole = var:set_list_val(Role1, day, ?var_day_day_guild_donate, Type, DayN + 1),
                    Exp = maps:get(guild_exp, RewardMap, 0),
                    GVal = maps:get(guild, RewardMap, 0),
                    guild:apply(async, GPid, {?MODULE, apply_donate, [{donate, RoleId, RolePid, Type, Exp, GVal}]}),
                    NewRole = role_trigger:fire([#evt_guild_donate{type = Type}, #evt_guild_donate_expend{type = Type, loss = Loss}], NRole),
                    log:log_gain(GL, Role, NewRole, ?log_guild_donate, util:fbin("捐献type:~w", [Type])),
                    MsgLog = util:fbin(?T("进行了~ts。"), [Name]),
                    guild_handle:add_guild_log(RoleId, Role#role.name, GPid, MsgLog, ?guild_donate_log),
                    push_base(NewRole),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} -> {false, Msg};
                {false, #gain{msg = Msg}} -> {false, Msg};
                Err ->
                    ?ERR("[~ts]捐献[type:~w]失败:~w", [Role#role.name, Type, Err]),
                    {false, ?T("背包已满，捐献失败")}
            end;
        _ ->
            {false, ?T("捐献类型不存在")}
    end;
donate(_Role, _Type) ->
    {false, ?T("你没有公会")}.

%% @doc 公会捐献处理
-spec apply_donate(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}}.
apply_donate(Guild = #guild{id = Gid, exp = Exp, day_exp = DayExp, lev = GLev, members = Members, donate_exp = DonateExp}, {Flag, RoleId, RolePid, Type, AddExp, GVal}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{donate = Donate, day_donate = DayDonate} ->
            Now = date:unixtime(),
            NewM = M#guild_member{donate = Donate + GVal, day_donate = DayDonate + GVal, day_donate_type = Type, day_donate_time = Now},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewDonateExp = case Flag of
                donate -> DonateExp + AddExp;
                _ -> DonateExp
            end,
            Guild1 = Guild#guild{members = NewMembers, donate_exp = NewDonateExp},
            AddExp0 = case Flag of
                gm -> AddExp;
                _ -> max(0, min(AddExp, guild_data:get_const(day_exp_max) - DayExp)) 
            end,
            case AddExp0 > 0 of
                true ->
                    NewGuild = #guild{lev = NewGLev} = do_lev(Guild1#guild{exp = Exp + AddExp0, day_exp = DayExp + AddExp0}),
                    case GLev < NewGLev of
                        true -> %% 公会升级 全部重新计算
                            notice:broadcast(guild, {self(), true}, sys_guild, color:msg(?T("公会提升至~ts级，这是全会成员的功劳！荣耀与我们同在！干杯！"), [{binary, util:to_binary(NewGLev)}])),
                            guild_member:mems_apply(Guild, all, {guild_member, set, [{set_lev, Gid, NewGLev}]});
                        _ -> pass
                    end,
                    guild_member:pack_send(NewGuild, all, 13518, {NewGuild, -1}),
                    case Flag of
                        donate ->
                            notice:alert({role_pid, RolePid}, util:fbin(?T("捐献成功，公会经验+~w，贡献+~w"), [AddExp0, GVal]));
                        guild_dun ->
                            notice:alert({role_pid, RolePid}, util:fbin(?T("成功战胜Boss，公会经验+~w"), [AddExp0]));
                        _ ->
                            notice:alert({role_pid, RolePid}, util:fbin(?T("捐献成功，公会经验+~w"), [AddExp0]))
                    end,
                    guild_member:pack_send(NewGuild, all, 13575, {NewDonateExp}),
                    {sync, NewGuild};
                _ ->
                    case Flag of
                        donate ->
                            notice:alert({role_pid, RolePid}, util:fbin(?T("捐献成功，今日公会经验获得已达上限，仅获得个人贡献+~w"), [GVal]));
                        _ ->
                            ok
                    end,
                    guild:sync_cache(Guild1, false),
                    guild_member:pack_send(Guild1, all, 13575, {NewDonateExp}),
                    {nosync, Guild1}
            end;
        _ ->
            ok
    end.

%% @doc 公会升级处理
do_lev(Guild = #guild{lev = GLev, exp = Exp}) ->
    case guild_data:get(GLev) of
        #guild_data{exp = NeedExp} when Exp >= NeedExp andalso NeedExp > 0 ->
            case guild_data:get(GLev + 1) of
                #guild_data{num = NewMemMax} -> do_lev(Guild#guild{lev = GLev + 1, exp = Exp - NeedExp, members_max = NewMemMax});
                _ -> Guild
            end;
        _ -> Guild
    end.

%% @doc 领取公会捐献进度宝箱
-spec donate_box(#role{}, BoxId :: integer()) -> {ok, #role{}} | {false, binary()}.
donate_box(RoleT = #role{guild_bag = #guild_bag{id = GuildId}}, BoxId) ->
    case check_donate_box(RoleT, BoxId) of
        {ok, #{boxes := Boxes, rewards := Rewards}, Role} ->
            Gains = format:val_to_gain(Rewards, make_guild),
            case role_gain:do_notice(Role, Gains) of
                {ok, GainRole} ->
%%                    NewRole = var:set_var(GainRole, five, ?var_day_five_guild_donate_exp_box, {GuildId, [BoxId | Boxes]}),
                    NewRole = var:set_var(GainRole, day, ?var_day_day_guild_donate_exp_box, {GuildId, [BoxId | Boxes]}),
                    log:log_gain(Gains, Role, NewRole, ?log_guild_donate, util:fbin(?LS("领取公会进度宝箱:~w"), [BoxId])),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]领取公会捐献进度宝箱id:~w失败：~w", [Role#role.name, BoxId, Err]),
                    {false, ?T("无法领取奖励")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 检查领取进度宝箱条件
check_donate_box(Role = #role{guild_bag = #guild_bag{pid = GPid, id = GuildId}}, BoxId) when is_pid(GPid) ->
    case guild_data:donate_box(BoxId) of
        #{box_val := BoxVal, rewards := Rewards = [_ | _]} ->
            {{OldGuildId, Boxes}, NewRole} = case var:get_var(Role, five, ?var_day_five_guild_donate_exp_box, {GuildId, []}) of
                {_, []} ->
                    {var:get_var(Role, day, ?var_day_day_guild_donate_exp_box, {GuildId, []}), Role};
                {OldTemp, Temp} ->
                    Role1 = var:set_var(Role, five, ?var_day_five_guild_donate_exp_box, {OldTemp, []}),
                    Role2 = var:set_var(Role1, day, ?var_day_day_guild_donate_exp_box, {OldTemp, Temp}),
                    {{OldTemp, Temp}, Role2}
            end,
            case OldGuildId =:= GuildId of
                true ->
                    case lists:member(BoxId, Boxes) of
                        false ->
                            DonateExp = get_donate_exp(GuildId),
                            case DonateExp >= BoxVal of
                                true ->
                                    {ok, #{rewards => Rewards, boxes => Boxes}, NewRole};
                                false ->
                                    {false, ?T("捐献宝箱进度值不足")}
                            end;
                        _ ->
                            {false, ?T("已领取过奖励")}
                    end;
                _ ->
                    {false, ?T("当天只能领取同一个公会的捐献宝箱哟")}
            end;
        _ ->
            {false, ?T("未知的捐献进度宝箱")}
    end;
check_donate_box(_Role, _BoxId) ->
    {false, ?T("请先加入一个公会")}.

%% @doc 获取捐献进度值
get_donate_exp(GuildId) ->
    case guild_lib:elem(GuildId, #guild.donate_exp) of
        {ok, Val} -> Val;
        _ -> 0
    end.

%% @doc 公会维护
-spec maintain(#guild{}) -> ok | {ok, #guild{}}.
maintain(G = #guild{id = Gid, name = GName, create_time = CreateTime, lev = Lev, exp = Exp, members_num = MemNum, members = Members}) ->
    case date:unixtime() - CreateTime > guild_data:get_const(maintain_start_time) of 
        true ->
            MinExp = guild_data:get_const(maintain_min_exp),
            case Lev =:= 1 andalso Exp < MinExp of
                true ->
                    ?INFO("公会[~ts]维护资金不足，自动解散, glev:~w exp:~w", [GName, Lev, Exp]),
                    case guild_handle:do_disband(G, sys) of 
                        {ok, NewG} ->
                            {stop, normal, NewG};
                        {false, Reason} ->
                            ?ERR("公会[~ts]解散失败:~ts", [GName, Reason]),
                            ok 
                    end;
                _ ->
                    #guild_data{maintain = LossExp} = guild_data:get(Lev),
                    notice:broadcast(guild, {self(), true}, sys_guild, color:msg(?T("公会扣除日常维护经验~ts"), [{deep_green, LossExp}])),
                    case Exp < LossExp andalso Lev > 1 of 
                        true -> %% 降级处理
                            ?INFO("公会[~ts]扣除维护经验 降级处理:lev:~w exp:~w loss_exp:~w", [GName, Lev, Exp, LossExp]),
                            NewLev = Lev - 1,
                            #guild_data{exp = LevExp, num = NewMemMax} = guild_data:get(NewLev), 
                            Members2 = 
                            case MemNum > NewMemMax of 
                                true -> %% 需要踢除成员处理
                                    ?INFO("公会[~ts]人数调整:~w=>~w", [GName, MemNum, NewMemMax]),
                                    Members1 = util:keys_sort([{asc, #guild_member.login_time}, #guild_member.post], Members),
                                    kick_member_maintain(Members1, MemNum - NewMemMax);
                                _ ->
                                    Members
                            end,
                            NewMembers = check_position_num(Members2, ?guild_post_vice_leader, NewLev),
                            NewG = G#guild{lev = NewLev, exp = max(0, Exp + LevExp - LossExp), members_max = NewMemMax, members_num = length(NewMembers), members = NewMembers},
                            guild_member:mems_apply(NewG, all, {guild_member, set, [{set_lev, Gid, NewLev}]}),
                            guild_member:pack_send(NewG, all, 13518, {NewG, -1}),
                            log_http:guild_sync(NewG),
                            {ok, NewG};
                        _ ->
                            ?INFO("公会[~ts]扣除维护经验:lev:~w exp:~w loss_exp:~w", [GName, Lev, Exp, LossExp]),
                            NewG = G#guild{exp = max(0, Exp - LossExp)},
                            guild_member:pack_send(NewG, all, 13518, {NewG, -1}),
                            {ok, NewG}
                    end
            end;
        _ ->
            ok 
    end.

reload_data(all) ->
    guild:apply(async, all, {guild_handle, reload_data, []});
reload_data(G = #guild{name = Name, lev = Lev, members_max = MemMax, members_num = _MemNum}) ->
    #guild_data{num = NewMemMax} = guild_data:get(Lev), 
    ?INFO("data_reload ~ts公会等级~w mem_max=~w=>~w", [Name, Lev, MemMax, NewMemMax]),
    NewG = G#guild{members_max = max(MemMax, NewMemMax)},
    guild_member:pack_send(NewG, all, 13518, {NewG, -1}),
    {ok, NewG}.

%% 维护踢除成员
kick_member_maintain(Members, 0) ->
    Members;
kick_member_maintain([#guild_member{id = RoleId, name = RName, pid = RolePid, post = ?guild_post_normal} | T], N) ->
    ?INFO("公会维护 玩家[~ts]被系统踢出公会", [RName]),
    guild_member:del(RoleId),
    ets:insert(guild_member_quit, {RoleId, 0}),
    role:apply(async, RolePid, {guild_member, set, [{quit, sys_kick}]}),
    kick_member_maintain(T, N - 1).

%% 检查职位数量
check_position_num(Members, Post, GLev) ->
    PostMembers = [M || M <- Members, M#guild_member.post =:= Post],
    PostMax = guild_data:get_position_num({Post, GLev}),
    case PostMax > 0 andalso length(PostMembers) > PostMax of 
        true ->
            PostMembers1 = util:keys_sort([{asc, #guild_member.login_time}], PostMembers),
            PostMembers2 = lists:sublist(PostMembers1, length(PostMembers) - PostMax),
            set_position_to_normal(PostMembers2, Members);
        _ -> Members 
    end.
set_position_to_normal([], Members) ->
    Members;
set_position_to_normal([M = #guild_member{id = RoleId} | T], Members) ->
    set_position_to_normal(T, lists:keyreplace(RoleId, #guild_member.id, Members, M#guild_member{post = ?guild_post_normal})).

%% @doc 0点更新处理
-spec zero_update(#guild{}, tuple()) -> ok.
zero_update(Guild = #guild{members = Members}, _) ->
    NewMembers = [M1#guild_member{day_donate = 0, day_donate_type = 0, day_donate_time = 0, day_dun_time = lists:max(guild_dun_data:get_buy_count())} || M1 <- Members],
    NewGuild = Guild#guild{members = NewMembers, recruit_num = 0, red_packet = [], day_exp = 0, donate_exp = 0, day_var = []},
    guild_member:pack_send(NewGuild, all, 13518, {NewGuild, -1}),
    guild_member:pack_send(NewGuild, all, 13546, {[]}),
    {ok, NewGuild}.

%% @doc 5点更新处理
-spec five_update(#guild{}) -> ok.
five_update(Guild = #guild{}) ->
%%    NewMembers = [M1#guild_member{day_donate = 0} || M1 <- Members],
%%    NewGuild = Guild#guild{members = NewMembers, day_exp = 0, donate_exp = 0},

    guild_member:pack_send(Guild, all, 13518, {Guild, -1}),
    {ok, Guild}.

%% @doc 创建公会条件检查
check_create_cond(#role{lev = Lev, m_vip = #m_vip{lev = VipLev}, guild_bag = #guild_bag{true_quit_time = TrueQuitTime, quit_post = QuitPost}}, Gname, Sign) ->
    NeedVip = guild_data:get_const(maintain_vip_condition),
    Now = date:unixtime(),
    LimitTime = util:if_true(QuitPost =:= 1, ?hour_s(?guild_leader_create_guild_cd), ?hour_s(?guild_mem_create_guild_cd)) + TrueQuitTime,
    case Now > LimitTime of
        true ->
            case Lev >= ?guild_min_lev of
                true when VipLev < NeedVip ->
                    {false, ?T("需要VIP2以上才能创建公会")};
                true ->
                    NLen = string_util:string_width(Gname),
                    %% ?INFO("===~w==>~w", [Gname, NLen]),
                    case keyword:check(name, Gname) of
                        false ->
                            {false, ?T("名字不合法")};
                        _ when NLen =< 2 orelse NLen > 12 ->
                            {false, ?T("名字长度不对")};
                        true ->
                            case keyword:check(base, Sign) of
                                false ->
                                    {false, ?T("宣言内容不合法")};
                                true -> true
                            end
                    end;
                false -> {false, ?T("等级不足")}
            end;
        _ when QuitPost =:= 1 ->
            {false, util:fbin(?T("解散公会不足~w小时，~ts后重新创建公会"), [?guild_leader_create_guild_cd, format:sec(LimitTime - Now)])};
        _ ->
            {false, util:fbin(?T("退公会不足~w小时，~ts后重新创建公会"), [?guild_mem_create_guild_cd, format:sec(LimitTime - Now)])}
    end.

%% @doc 发送公会邮件
-spec send_mail(#role{}, bitstring()) -> {false, bitstring()} | {ok, #role{}}.
send_mail(_Role, Content) when byte_size(Content) > 300 ->
    {false, ?T("内容太长")};
send_mail(Role = #role{guild_bag = #guild_bag{id = GuildId, pid = GPid}}, Content) when is_pid(GPid) ->
    case guild_member:check_post(Role, set_sign) of
        {false, Reason} ->
            {false, Reason};
        true ->
            Num = var:get_var(Role, day, ?var_day_guild_send_mail_num, 0),
            case Num >= 3 of
                true ->
                    {false, ?T("已达到今日发送上限")};
                _ ->

                    case keyword:check(base, Content) of
                        true ->
                            case guild_lib:elem(GuildId, #guild.members) of
                                {ok, Members} ->
                                    case length(Members) of
                                        1 ->
                                            {false, ?T("暂时无法发送邮件")};
                                        _ ->
                                            MembersId = [MId || #guild_member{id = MId} <- Members, MId =/= Role#role.id],
                                            mail:send(MembersId, {?T("公会邮件"), Content, [], [], ?LS("会长公会邮件")}),
                                            NRole = var:set_var(Role, day, ?var_day_guild_send_mail_num, Num + 1),
                                            {ok, NRole}
                                    end;
                                _ ->
                                    {false, ?T("暂时无法发送邮件")}
                            end;
                        _ ->
                            {false, ?T("内容违法")}
                    end
            end
    end;
send_mail(_Role, _Content) ->
    {false, ?T("你没有公会")}.

gm_set_leader_time(Guild = #guild{leader_id = LeaderId, members = Members}) ->
    case lists:keyfind(LeaderId, #guild_member.id, Members) of
        M = #guild_member{} ->
            NewM = M#guild_member{login_time = date:unixtime() - ?day_s(5)},
            NewMembers = lists:keyreplace(LeaderId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            guild_member:pack_send(NewGuild, all, 13518, {NewGuild, -1}),
            {sync, NewGuild};
        _ ->
            ok
    end.
