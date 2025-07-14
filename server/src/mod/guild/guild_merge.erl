%%----------------------------------------------------
% 公会合并
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_merge).
-export([
    load/1
    ,is_merge/1
    ,push_req/1
    ,push_reply/1
    ,push_flag/1
    ,timeout/1
    ,req/3
    ,reply/3
    ,apply_merge/2
    ,apply_merge2/2
]).
-include("common.hrl").
-include("guild.hrl").
-include("role.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("game_assets.hrl").

%% @doc 加载处理
-spec load(#guild{}) -> ok.
load(#guild{id = GuildId}) ->
    case ets:lookup(guild_merge, GuildId) of 
        [#g_merge{end_time = EndTime}] ->
            guild:apply(async, self(), {guild_merge_check, max(60, EndTime - date:unixtime()) * 1000, {?MODULE, timeout, []}});
        _ -> skip 
    end,
    ok.

%% 是否公会合并申请中
-spec is_merge(guild_id()) -> true | false.
is_merge(GuildId) ->
    ets:lookup(guild_merge, GuildId) =/= [].

%% @doc 当前请求合并信息 发起方为自己公会
-spec push_req(#role{}) -> ok.
push_req(#role{guild_bag = #guild_bag{id = Gid}}) when Gid =/= {0,<<>>} ->
    sys_conn:pack_send(13571, {ets:lookup(guild_merge, Gid)}),
    ok;
push_req(_) ->
    ok.

%% @doc 当前需回复请求信息
-spec push_reply(#role{}) -> ok.
push_reply(Role = #role{guild_bag = #guild_bag{id = Gid}}) when Gid =/= {0,<<>>} ->
    case guild_member:check_post(Role, guild_merge) of
        true ->
            L = ets:match_object(guild_merge, #g_merge{gid2 = Gid, _ = '_'}),
            sys_conn:pack_send(13572, {0, L});
        _ -> skip 
    end,
    ok;
push_reply(_) ->
    ok.

%% @doc 推送标识
-spec push_flag(#role{}) -> ok.
push_flag(Role = #role{guild_bag = #guild_bag{id = GuildId}}) ->
    case guild_member:check_post(Role, guild_merge) of
        true ->
            L = ets:match_object(guild_merge, #g_merge{gid2 = GuildId, _ = '_'}),
            [sys_conn:pack_send(16800, {11, [{1,Rid},{11,Gid}], [{2,RSrvId},{3,RName},{12,GSrvId},{13, Gname}], 0}) 
             || #g_merge{gid = {Gid,GSrvId}, gname = Gname, role_id = {Rid, RSrvId}, rname = RName} <- L];
        _ -> skip 
    end,
    ok.

%% @doc 合并请求超时处理
-spec timeout(#guild{}) -> ok.
timeout(Guild = #guild{id = GuildId}) ->
    case ets:take(guild_merge, GuildId) of 
        [GMerge = #g_merge{role_id = RoleId, gold = Gold, gid2 = GuildId2}] ->
            ets:delete(guild_merge, GuildId),
            dets:delete(guild_merge, GuildId),
            guild_member:pack_send(Guild, {post, guild_merge}, 13571, {[]}),
            guild_member:pack_send(GuildId2, {post, guild_merge}, 13572, {2, [GMerge]}),
            mail:send(RoleId, {?T("公会合并超时"), ?T("公会合并超时，消耗返还"), [{?assets_gold, Gold}], [], ?mail_remark_guild}),
            ok;
        _ -> skip 
    end,
    ok.

%% @doc 公会合并申请
-spec req(#role{}, guild_id(), 0..1) -> {ok, #role{}} | {false, bitstring()} | ok.
req(#role{guild_bag = #guild_bag{id = GuildId}}, GuildId, _) ->
    {false, ?T("请选择其它公会")};
req(Role = #role{id = RoleId = {Rid, RSrvId}, name = RName, guild_bag = #guild_bag{id = GuildId = {Gid, GSrvId}, name = Gname, lev = GLev, pid = GPid}}, TarGuildId, 1) ->
    NeedGLev = guild_data:get_const(guild_merge_lev),
    case check_base(Role) of
        {false, Reason} ->
            {false, Reason};
        true when GLev < NeedGLev ->
            {false, util:fbin(?T("公会等级达到~w级后才可合并"), [NeedGLev])};
        true ->
            case check_req(GuildId, TarGuildId) of 
                true ->
                    case guild_lib:info(by_id, TarGuildId) of 
                        {ok, #guild{lev = GLev2}} when GLev2 < NeedGLev ->
                            {false, util:fbin(?T("对方公会等级不足~w级"), [NeedGLev])};
                        {ok, G2 = #guild{name = GName2}} ->
                            NeedGold = guild_data:get_const(merge_cost),
                            GL = [#loss{label = gold, val = NeedGold}],
                            case role_gain:do(Role, GL) of 
                                {false, _} ->
                                    {false, <<>>};
                                {ok, NRole} ->
                                    case check_merge(GuildId, G2) of 
                                        true ->
                                            Now = date:unixtime(),
                                            GMerge = #g_merge{gid = GuildId, gname = Gname, gid2 = TarGuildId, gname2 = GName2, role_id = RoleId, rname = RName, gold = NeedGold, end_time = Now + guild_data:get_const(merge_time)},
                                            ets:insert(guild_merge, GMerge),
                                            dets:insert(guild_merge, GMerge),
                                            guild_member:pack_send(Role, {post, guild_merge}, 13571, {[GMerge]}),
                                            guild_member:pack_send(TarGuildId, {post, guild_merge}, 13572, {1, [GMerge]}),
                                            guild_member:pack_send(TarGuildId, {post, guild_merge}, 16800, {11, [{1,Rid},{11,Gid}], [{2,RSrvId},{3,RName},{12,GSrvId},{13, Gname}], 0}),
                                            guild:apply(async, GPid, {guild_merge_check, guild_data:get_const(merge_time) * 1000, {?MODULE, timeout, []}}),
                                            notice:alert(util:fbin(?T("向~ts发起合并请求，等待对方确认"), [GName2])),
                                            {ok, NRole};
                                        {false, Reason} ->
                                            {false, Reason}
                                    end
                            end;
                        _ ->
                            {false, ?T("获取对方公会信息失败")}
                    end;
                {false, Reason} ->
                    {false, Reason}
            end 
    end;
req(Role = #role{guild_bag = #guild_bag{id = GuildId}}, TarGuildId, _Type) ->
    case guild_member:check_post(Role, guild_merge) of
        {false, Reason} ->
            {false, Reason};
        true ->
            case ets:take(guild_merge, GuildId) of 
                [] ->
                    sys_conn:pack_send(13571, {[]}),
                    {false, ?T("没有申请信息")};
                [GMerge = #g_merge{role_id = RoleId, gold = Gold, gid2 = TarGuildId}] ->
                    ets:delete(guild_merge, GuildId),
                    dets:delete(guild_merge, GuildId),
                    guild_member:pack_send(Role, {post, guild_merge}, 13571, {[]}),
                    guild_member:pack_send(TarGuildId, {post, guild_merge}, 13572, {2, [GMerge]}),
                    mail:send(RoleId, {?T("公会合并取消"), ?T("公会合并取消，消耗返还"), [{?assets_gold, Gold}], [], ?mail_remark_guild}),
                    notice:alert(?T("取消合并成功")),
                    ok;
                _ ->
                    {false, ?T("系统异常")} 
            end 
    end;
req(_Role, _TarGuildId, _Type) ->
    {false, ?T("你没有公会")}.
check_req(GuildId, TarGuildId) ->
    case ets:lookup(guild_merge, GuildId) of 
        [] ->
            case ets:lookup(guild_merge, TarGuildId) of 
                [] ->
                    true;
                [#g_merge{gid2 = GuildId}] ->
                    {false, ?T("对方公会已向本公会发起合并申请，请先处理该请求")};
                _ ->
                    {false, ?T("对方已向其它公会发起合并申请")}
            end;
        [#g_merge{gid2 = TarGuildId}] ->
            {false, ?T("合并请求已发送过，请等待对方处理")};
        _ ->
            {false, ?T("当前已请求与其它公会合并")}
    end. 

%% @doc 公会合并回复处理
-spec reply(#role{}, guild_id(), 0..1) -> ok | {false, bitstring()}.
reply(Role = #role{pid = RolePid, guild_bag = #guild_bag{id = GuildId, pid = GPid}}, TarGuildId, 1) ->
    case check_base(Role) of
        {false, Reason} ->
            {false, Reason};
        true ->
            case ets:take(guild_merge, TarGuildId) of 
                [GMerge = #g_merge{gid2 = GuildId}] ->
                    ets:delete(guild_merge, TarGuildId),
                    dets:delete(guild_merge, TarGuildId),
                    guild_member:pack_send(TarGuildId, {post, guild_merge}, 13571, {[]}),
                    guild_member:pack_send(Role, {post, guild_merge}, 13572, {2, [GMerge]}),
                    guild:apply(async, GPid, {?MODULE, apply_merge, [{RolePid, GMerge}]}),
                    ok;
                _ ->
                    ok 
            end
    end;
reply(Role = #role{guild_bag = #guild_bag{id = GuildId}}, TarGuildId, _) ->
    case guild_member:check_post(Role, guild_merge) of
        {false, Reason} ->
            {false, Reason};
        true ->
            case ets:take(guild_merge, TarGuildId) of 
                [GMerge = #g_merge{role_id = RoleId, gold = Gold, gid2 = GuildId}] ->
                    ets:delete(guild_merge, TarGuildId),
                    dets:delete(guild_merge, TarGuildId),
                    mail:send(RoleId, {?T("公会合并拒绝"), ?T("对方不同意合并，消耗返还"), [{?assets_gold, Gold}], [], ?mail_remark_guild}),
                    guild_member:pack_send(TarGuildId, {post, guild_merge}, 13571, {[]}),
                    guild_member:pack_send(Role, {post, guild_merge}, 13572, {2, [GMerge]}),
                    notice:alert(?T("您拒绝了合并要求")),
                    ok;
                _ ->
                    ok 
            end
    end.

%% 判断活动
check_base(Role) ->
    case guild_member:check_post(Role, guild_merge) of
        {false, Reason} ->
            {false, Reason};
        true ->
            true
    end.

%% @doc 判断2个公会是否能合并
check_merge(GuildId = {_, _}, G2) ->
    case guild_lib:info(by_id, GuildId) of 
        {ok, G} -> check_merge(G, G2);
        _ -> {false, ?T("获取公会信息失败")}
    end;
check_merge(#guild{lev = GLev1, members_num = Num1, members_max = Max1}, #guild{lev = GLev2, members_num = Num2, members_max = Max2}) ->
    NeedGLev = guild_data:get_const(guild_merge_lev),
    MaxNum = max(Max1, Max2),
    if 
        GLev1 < NeedGLev ->
            {false, util:fbin(?T("公会等级达到~w级后才可合并"), [NeedGLev])};
        GLev2 < NeedGLev ->
            {false, util:fbin(?T("对方公会等级不足~w级"), [NeedGLev])};
        Num1 + Num2 > MaxNum ->
            {false, ?T("双方公会总人数超出上限，请先清理")};
        true ->
            true
    end.

%% @doc 公会合并处理
apply_merge(G1, {RolePid, #g_merge{gid = SendGuildId, role_id = RoleId, gold = Gold}}) ->
    case guild:apply(sync, SendGuildId, {?MODULE, apply_merge2, [G1]}) of 
        {error, _} ->
            mail:send(RoleId, {?T("公会合并失败"), ?T("公会已不存在,消耗返还"), [{?assets_gold, Gold}], [], ?mail_remark_guild}),
            notice:alert({role_pid, RolePid}, ?T("合并失败")),
            ok;
        {false, Reason} ->
            mail:send(RoleId, {?T("公会合并失败"), ?T("公会合并失败,消耗返还"), [{?assets_gold, Gold}], [], ?mail_remark_guild}),
            notice:alert({role_pid, RolePid}, Reason),
            ok;
        {ok, G2} ->
            notice:alert({role_pid, RolePid}, ?T("合并成功")),
            {ok, do_merge(G1, G2)};
        ok ->
            notice:alert({role_pid, RolePid}, ?T("合并成功")),
            {stop, normal, G1} 
    end.

%% 公会合并处理
apply_merge2(G1 = #guild{lev = GLev1}, G2 = #guild{lev = GLev2}) ->
    case check_merge(G2, G1) of 
        {false, Reason} ->
            {ok, {false, Reason}};
        true when GLev2 > GLev1 ->
            {stop, normal, {ok, G1}};
        true ->
            {ok, ok, do_merge(G1, G2)} 
    end.

%% 合并处理
do_merge(G1 = #guild{id = GuildId1, pid = GPid1, name = Gname1, leader_name = LeaderName, lev = GLev1, members = Members1, members_max = Max1}, G2 = #guild{id = GuildId2, members = Members2, members_max = Max2, name = Gname2}) ->
    [guild_member:add(RoleId, GuildId1) || #guild_member{id = RoleId} <- Members2],
    Members2_0 = [M#guild_member{post = ?guild_post_normal} || M <- Members2],
    NewMembers = Members1 ++ Members2_0,
    NewG = G1#guild{members_max = max(Max1, Max2), members_num = length(NewMembers), members = NewMembers},
    %% 角色信息同步
    guild_member:mems_apply(Members2, all, {guild_member, set, [{switch_guild, GuildId2, GuildId1, GPid1, Gname1, GLev1, ?guild_post_normal}]}),
    send_merge_mail(Members1, Gname2),
    send_merge_mail(Members2, Gname1),
    guild_member:pack_send(NewG, all, 13542, {0, NewMembers}),
    guild_member:pack_send(NewG, all, 13518, {NewG, -1}),
    %% 其它系统信息同步
    guild_rank:exit_rank(GuildId2),
    ets:insert(guild_list, NewG),
    ets:delete(guild_list, GuildId2),
    dets:delete(guild_list, GuildId2),
    guild_mem_red_packet:disband(GuildId2),
    log_http:guild_sync(G2#guild{members_num = 0}),
    log_http:guild_sync(NewG),
    ?INFO("------- 公会[~ts]和[~ts]合并为[~ts]，新会长-->[~ts]", [Gname1, Gname2, Gname1, LeaderName]),
    NewG.
send_merge_mail([], _) ->
    ok;
send_merge_mail([#guild_member{id = RoleId} | T], Gname) ->
    mail:send(RoleId, {?T("公会合并通知"), color:msg(?T("领主大人，您的公会现已和~ts合并，大家共同把公会发展得更好吧！"), [{deep_green,Gname}]), [], [], ?mail_remark_guild}),
    send_merge_mail(T, Gname).
