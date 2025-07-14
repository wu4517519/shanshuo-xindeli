%%----------------------------------------------------
%  聊天处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say).
-export([
    ready/1
    ,translate/2
    ,speak/2
    ,do_check_speak/3
    ,init/0
    ,pack_speak/2
    ,mention/3
    ,read_mention/2
    ,say_history/1
    , lookup_say_history/1
    ,silent/4
    ,replace_emoji/2
    ,check_ban/1
]).
-include("common.hrl").
-include("role.hrl").
-include("say.hrl").
-include("pos.hrl").
-include("guild.hrl").
-include("vip.hrl").
-include("avatar.hrl").
-include("var.hrl").
-include("honor.hrl").
-include("trigger.hrl").
-include("cluster_dynamic_group.hrl").
-include("role_misc.hrl").
-include("arena_team.hrl").

-define(chat_compile_ver, 4).

%% @doc 登录成功准备
-spec ready(#role{}) -> ok.
ready(Role = #role{id = RoleId, lev = Lev, guild_bag = #guild_bag{pid = GuildPid}}) ->
    {ProvinceName, _CityName} = role_misc:get_city_name(Role),
    say_mgr:info({world_say_push, RoleId, get('@conn_pid'), ProvinceName, Lev}),
    guild:info(GuildPid, {say_push, get('@conn_pid')}),
    arena_team_lib:push_team_msg(Role),
    re_mention(Role),
    ok.

%% @doc 初始化
init() ->
    #m_say{}.

%% @doc 翻译结果广播
-spec translate(#role{}, tuple()) -> ok.
translate(Role = #role{id = {Rid, RSrvId}}, {Channel, TId, SayMsg}) ->
    Data = #{msg => SayMsg, len => 0, channel => Channel},
    case check_speak(Role, Data) of
        {false, Reason} ->
            {false, Reason};
        {false, Reason, NRole} ->
            {false, Reason, NRole};
        {send_self, Reason, NRole} -> %% 只回发给自己
            ?DEBUG("~ts语音存在问题,只发给自己：~ts", [Role#role.name, Reason]),
%%            FilterMsg = keyword:filter(SayMsg),
%%            role:pack_send(12763, {Channel, TId, FilterMsg}),
            {false, Reason, NRole};
        ok ->
            {FilterMsg, KeyWords} = keyword:filter_return_keyword(SayMsg),
            translate_broadcast(Role, Channel, {Channel, TId, FilterMsg}),
            log:chat(Role, Channel, <<>>, SayMsg, KeyWords),
            insert_say_history({Rid, RSrvId}, {Channel, FilterMsg}),
            ok
    end.
translate_broadcast(_Role, ?say_channel_world, SayData) ->
    role_group:pack_send(world, 12763, SayData);
translate_broadcast(_Role, ?say_channel_cross, SayData) ->
    case cluster_dynamic_group:group_cast(?cluster_group_type_normal, role_group, pack_send, [world, 12763, SayData]) of
        false ->
            notice:alert(?T("当前与跨服时空断开连接，请耐心等待下次跨服重组"));
        _ ->
            ok
    end;
translate_broadcast(Role, ?say_channel_guild, SayData) ->
    guild_member:pack_send(Role, all, 12763, SayData);
translate_broadcast(Role, ?say_channel_team, SayData) ->
    arena_team_action:translate_broadcast(Role, SayData);
translate_broadcast(Role, ?say_channel_province, SayData) ->
%%    PName = util:get(province_name, <<>>),
    {PName, _CityName} = role_misc:get_city_name(Role),
    case cluster_lib:cast(all, role_group, cond_send, [{province, PName, misc_data:get_const(province_level)}, 12763, SayData]) of
        {error, _} ->
            notice:alert(?T("当前与跨服时空断开连接，请耐心等待下次跨服重组"));
        _ -> ok
    end;
translate_broadcast(_Role, _Channel, _SayData) ->
    ok.

%% @doc 聊天说话
-spec speak(#role{}, map()) -> ok | {false, bitstring()} | {false, bitstring(), #role{}}.
speak(Role, Data = #{from := sys, msg := SayMsg, len := Len, channel := Channel}) ->
    case do_check_speak(lev, Role, Data) of
        ok ->
            CheckWord = maps:get(check, Data, <<>>),
            case CheckWord == <<>> of
                true ->
                    SayMsgData = pack_speak(Role, {Channel, Len, SayMsg}),
                    notice:alert(maps:get(alert, Data, ?T("分享成功"))),
                    speak_broadcast(Role, Data, Channel, SayMsgData);
                _ ->
                    case do_check_speak([channel, ad, banned, ad2, cd, space, ban_word], Role, Data#{msg => CheckWord, msg2 => CheckWord}) of
                        ok ->
                            SayMsgData = pack_speak(Role, {Channel, Len, SayMsg}),
                            notice:alert(maps:get(alert, Data, ?T("分享成功"))),
                            speak_broadcast(Role, Data, Channel, SayMsgData);
                        _ERR ->
                            ?DEBUG("分享失败 ~w", [_ERR]),
                            ok
                    end
            end;
        {false, Msg} ->
            notice:alert(Msg),
            ok
    end;
speak(Role = #role{id = {Rid, RSrvId}, name = RoleName}, Data = #{msg := SayMsg, len := Len, channel := Channel}) ->
    case check_speak(Role, Data) of
        {false, Reason} ->
            {false, Reason};
        {false, Reason, NRole} ->
            {false, Reason, NRole};
        {send_self, Reason, NRole} -> %% 只回发给自己
            ?DEBUG("~ts信息存在问题,只发给自己：~ts", [Role#role.name, Reason]),
            {false, Reason, NRole};
        ok ->
            {FilterMsg, KeyWords} = case Len of
                                        1 -> {SayMsg, []};
                                        _ -> keyword:filter_return_keyword(SayMsg)
                                    end,
            SayMsgData = pack_speak(Role, {Channel, Len, FilterMsg}),
            case speak_broadcast(Role, Data, Channel, SayMsgData) of
                ok when Len =/= 1 ->
                    SenderInfo = {Rid, RSrvId, RoleName, Channel, SayMsg},
                    erlang:send_after(1000, say_mgr, {mention, SayMsg, Channel, SenderInfo}),
                    log:chat(Role, Channel, <<>>, SayMsg, KeyWords),
                    insert_say_history({Rid, RSrvId}, {Channel, FilterMsg}),
                    ok;
                Ret -> Ret
            end
    end.

%% @doc 打包角色
-spec pack_speak(#role{}, tuple()) -> tuple().
pack_speak(
  Role = #role{id = {Rid, SrvId}, name = Name, face_id = FaceId, lev = Lev, sex = Sex, career = Career, capacity = Capacity, m_vip = #m_vip{lev = VipLev}, guild_bag = #guild_bag{id = GuildId, name = GuildName, post = Post}, m_avatar = #m_avatar{used = AvatarUsed}, m_say = #m_say{used = ChatBubbleBid}, m_honor = #m_honor{used = Honor}},
  {Channel, Len, SayMsg}
 ) ->
    ExtList1 = case Channel of
        ?say_channel_guild -> [{?say_ext_type_guild_post, Post}];
        ?say_channel_team -> [{?keyword_type_team_leader, arena_team_lib:is_leader(Role)}];
        _ ->
            ArenaLev = arena:role_score_lev(Role),
            case ArenaLev > 0 of 
                true -> [{?say_ext_type_arena, ArenaLev}];
                _ -> []
            end
    end,
    ExtList = case Honor of
        Honor when is_integer(Honor) andalso Honor =/= 0 ->
            [{?say_ext_type_honor, Honor} | ExtList1];
        _ ->
            ExtList1
    end,
%%    IsShowVip = var:get_var(Role, other, ?var_other_is_show_vip, 0),
%%    NewIsShowVip = util:if_true(Lev >= vip_data:get_const(vip_hide_lev), IsShowVip, 0),
    NewIsShowVip = 0,
%%    ProvinceNameT = util:get(province_name, <<>>),
    {ProvinceNameT, CityName} = role_misc:get_city_name(Role),
    ProvinceName = util:if_true(ProvinceNameT =:= <<>>, ?T("神秘之地"), ProvinceNameT),
%%    CityName = util:get(city_name, <<>>),
    {Province, City} = case Channel of
        ?say_channel_province -> {ProvinceName, util:if_true(CityName =:= <<>>, ProvinceName, CityName)};
        _ -> {<<>>, <<>>}
    end,
    %%ExtList = attack_city_lib:post_say_pre_flag(Role) ++ ExtList1,
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {[{Rid, SrvId, Name, util:if_true(holiday_return_new:is_return({Rid, SrvId}) =:= ?true, FaceId * 10000, FaceId), Lev, Sex, Career, VipLev, NewIsShowVip, Province, City, Capacity, AvatarUsed, ChatBubbleBid, ExtList, GuildId, GuildName, FaceUpdateTime, FaceFile}], Channel, Len, SayMsg, date:unixtime()}.
%%
speak_broadcast(Role, #{auto_cross := true}, Channel = ?say_channel_world, SayData) ->
    case sys_env:get(group_id) of 
        0 ->
            role_group:pack_send(world, 12761, SayData),
            say_mgr:info({say, ?say_channel_world, SayData}),
            role_trigger:async_fire(Role, #evt_say{channel = Channel}),
            ok;
        _ ->
            NewSayData = setelement(2, SayData, ?say_channel_cross),
            cluster_dynamic_group:group_cast(?cluster_group_type_normal, say_mgr, info, [{say, ?say_channel_cross, NewSayData}]),
            cluster_dynamic_group:group_cast(?cluster_group_type_normal,role_group, pack_send, [world, 12761, NewSayData]),
            ok
    end;
speak_broadcast(Role, _ExtData, Channel = ?say_channel_world, SayData) ->
    role_group:pack_send(world, 12761, SayData),
    say_mgr:info({say, ?say_channel_world, SayData}),
    role_trigger:async_fire(Role, #evt_say{channel = Channel}),
    ok;
speak_broadcast(_Role, _ExtData, ?say_channel_cross, SayData) ->
    case cluster_dynamic_group:group_cast(?cluster_group_type_normal, say_mgr, info, [{say, ?say_channel_cross, SayData}]) of
        false ->
            notice:alert(?T("当前与跨服时空断开连接，请耐心等待下次跨服重组"));
        _ ->
            cluster_dynamic_group:group_cast(?cluster_group_type_normal, role_group, pack_send, [world, 12761, SayData])
    end,
    ok;
speak_broadcast(#role{guild_bag = #guild_bag{pid = GuildPid}}, _ExtData, ?say_channel_guild, SayData) ->
    case is_pid(GuildPid) of
        true ->
            guild:info(GuildPid, {say, SayData, true}),
            ok;
        _ ->
            {false, ?T("你没有公会")}
    end;
speak_broadcast(Role, _ExtData, ?say_channel_team, SayData) ->
    arena_team_action:speak(Role, SayData);
speak_broadcast(#role{pos = #pos{map_id = MapId, srv_id = SrvId}}, _ExtData, ?say_channel_map, SayData) ->
    cluster_lib:cast(SrvId, map, pack_send_to_all, [MapId, 12761, SayData]),
    ok;
speak_broadcast(Role, _ExtData, ?say_channel_province, SayData) ->
%%    PName = util:get(province_name, <<>>),
    {PName, _CityName} = role_misc:get_city_name(Role),
    case cluster_lib:cast(all, say_mgr, info, [{say, ?say_channel_province, PName, SayData}]) of
        {error, _} ->
            notice:alert(?T("当前与跨服时空断开连接，请耐心等待下次跨服重组"));
        _ ->
            cluster_lib:cast(all, role_group, cond_send, [{province, PName, misc_data:get_const(province_level)}, 12761, SayData])
    end,
    ok;
speak_broadcast(_Role, _ExtData, ?say_channel_team, _SayData) ->
    {false, ?T("你没有队伍")};
speak_broadcast(_Role, _ExtData, _Channel, _SayData) ->
    ok.

%% @doc 判断是否能进行聊天处理
-spec check_speak(#role{}, map()) -> ok | {false, bitstring()} | {false, bitstring(), #role{}} | {send_self, bitstring(), #role{}}.
check_speak(Role = #role{lev = Lev}, Data = #{msg := SayMsg}) ->
    %% L = [lev, channel, ad, banned, msg_len, cross,cd, ad2, space, repeak],
    L = [lev, channel, emulator, ad, banned, sys_ban, ad2, msg_len, cross,cd, space, repeak2, voice, sign],
    {NSayMsg, NoNameMsg, Flag} = replace_mention(SayMsg),
    case Flag == true andalso Lev < say_data:const(at_condition) of
        true ->
            {send_self, <<>>, Role};
        _ ->
            NSayMsg2 = replace_emoji(NSayMsg, <<>>),  %% 防止影响其他地方的判断
            NoNameMsg2 = replace_emoji(NoNameMsg, <<>>),  %% 艾特的名字也去掉，避免算入重复计算
            do_check_speak(L, Role, Data#{msg => NSayMsg, msg2 => NSayMsg2, msg3 => NoNameMsg2, origin_msg => SayMsg})
    end.
do_check_speak([], _Role, _Data) ->
    ok;
do_check_speak([Label | T], Role, Data) ->
    case do_check_speak(Label, Role, Data) of
        ok -> do_check_speak(T, Role, Data);
        Ret -> Ret
    end;
do_check_speak(_, #role{misc = #role_misc{need_captcha = 1}}, _) ->
    {false, <<>>};
do_check_speak(lev, #role{lev = Lev}, #{channel := Channel}) ->
    LimitLev = case Channel of
         ?say_channel_cross      -> misc_data:get_const(cross_level);        %% 跨服聊天
         ?say_channel_world      -> 20;        %% 世界10级
         ?say_channel_province   -> misc_data:get_const(province_level);         %% 同城5级
%%         ?say_channel_map        -> 1;        %% 地图10级
%%         ?say_channel_guild      -> 1;        %% 家族1级
         ?say_channel_team       -> arena_team_data:get_const(open_lev);        %% 组队1级
%%         ?say_channel_private    -> 15;       %% 私聊等级
         _                       -> 1
     end,
    util:if_true(Lev >= LimitLev, ok, {false, util:fbin(?T("等级不足~w级, 频道未开启"), [LimitLev])});
do_check_speak(channel, _Role, #{channel := Channel}) ->
    util:if_true(lists:member(Channel, ?say_channel_list), ok, {false, ?T("频道异常")});
do_check_speak(emulator, Role = #role{lev = Lev, m_vip = #m_vip{lev = VipLev}}, _Data) ->
    case get(emulator) of 
        <<"true">> when Lev < 50 andalso VipLev < 1 ->
            Now = date:unixtime(),
            case get(emulator_say_time) of 
                {Time, _} when Now - Time > 7200 ->
                    put(emulator_say_time, {Now, 1}),
                    ok;
                {_Time, N} when N >= 2 ->
                    {send_self, <<>>, Role};
                {Time, N} ->
                    put(emulator_say_time, {Time, N + 1}),
                    ok;
                _ ->
                    put(emulator_say_time, {Now, 1}),
                    ok
            end;
        _ ->
            ok 
    end;
do_check_speak(banned, Role = #role{lev = Lev, banned_time = BannedTime}, _Data) ->
    Reason = util:if_true(Lev > 30, <<>>, <<>>),
    util:if_true(date:unixtime() >= BannedTime, ok, {send_self, Reason, Role});
do_check_speak(msg_len, _Role, #{msg := SayMsg}) ->
    MsgLen = string_util:utf8_len(SayMsg),
    util:if_true(MsgLen =< ?say_limit_len andalso MsgLen > 0, ok, {false, ?T("消息过长")});
do_check_speak(sys_ban, _Role, #{channel := Channel}) ->
    case sys_env:get(sys_ban_channel, []) of
        BanList = [_ | _] ->
            util:if_true(lists:member(Channel, BanList), {false, ?T("频道维护中，暂未开放")}, ok);
        _ ->
            ok
    end;
do_check_speak(cd, _Role, #{channel := Channel}) ->
    Platform = sys_env:get(platform),
    TimeMs = case Channel of
          _ when Platform == "release2" -> 0;
          ?say_channel_cross      -> say_data:const(cooldown_cross_service) * 1000;   %% 跨服10秒
          ?say_channel_world      -> say_data:const(cooldown_world) * 1000;           %% 世界10秒
          ?say_channel_map        -> 9000;        %% 地图9秒
          ?say_channel_guild      -> say_data:const(cooldown_guild) * 1000;         %% 家族1秒
          ?say_channel_team       -> 1000;         %% 组队1秒
          ?say_channel_private    -> 1000;        %% 私聊
          ?say_channel_province   -> say_data:const(cooldown_same_province) * 1000;        %% 同城5秒
          _                       -> 100
      end,
    util:if_true(role_misc:check_cd({speak_cd, Channel}, TimeMs), ok, {false, ?T("说话太快")});
do_check_speak(ad, Role = #role{id = RoleId, lev = Lev, m_vip = #m_vip{lev = VipLev}}, #{msg := SayMsg}) ->
    case Lev >= 80 orelse VipLev >= 4 of
        true -> ok;
        _ ->
            case keyword:is_ad(Lev, SayMsg) of
                true -> ok;
                {false, AdWord} ->
                    case keyword:ad_type(AdWord) of
                        ?keyword_type_interdict ->
                            log:save(report, {Role, util:fbin("发放了广播信息 后台自动封号关键词:~ts => ~ts", [AdWord, SayMsg])}),
                            ?INFO("~ts发放了广播信息 自动封号:~ts => ~ts  word=~w", [Role#role.name, AdWord, SayMsg, AdWord]),
                            role:stop(async, self(), interdict, ?T("您的账号出现异常，请联系GM！")),
                            {false, <<>>, Role#role{interdict_time = date:unixtime() + 86400}};
                        ?keyword_type_banned ->
                            log:save(report, {Role, util:fbin("发放了广播信息 后台自动禁言关键词:~ts => ~ts", [AdWord, SayMsg])}),
                            ?INFO("~ts发放了广播信息 自动禁言:~ts => ~ts word=~w", [Role#role.name, AdWord, SayMsg, AdWord]),
                            var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), date:unixtime() + 10800}),
                            {send_self, <<>>, Role#role{banned_time = date:unixtime() + 10800}};
                        _ ->
                            N = util:get(say_keyword_ad, 0),
                            case N + 1 > 4 of    %% 有的词由于过滤，所以会到这里来（比如 +群 这种有特殊符号的，那只有一个群字也会进来），倘若多次中招就先封了再说
                                false ->
                                    put(say_keyword_ad, N + 1),
                                    ok;
                                _ ->
                                    log:save(report, {Role, util:fbin("发放了广播信息 后台自动禁言关键词 模糊词:~ts => ~ts", [AdWord, SayMsg])}),
                                    ?INFO("~ts发放了广播信息 自动禁言:~ts => ~ts word=~w", [Role#role.name, AdWord, SayMsg, AdWord]),
                                    var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), date:unixtime() + 10800}),
                                    {send_self, <<>>, Role#role{banned_time = date:unixtime() + 10800}}
                            end
                    end
            end
    end;
%% do_check_speak(cross, _Role, {?say_channel_cross, _Len, _SayMsg}) ->
%%     case group_control:check(?group_control_sys_chat) of
%%         {true, _} -> ok;
%%         {false, Reason} -> {false, Reason}
%%     end;
do_check_speak(cross, _Role, _Data) ->
    ok;
do_check_speak(repeak, Role = #role{id = RoleId, lev = Lev, m_vip = #m_vip{lev = VipLev}}, #{msg := SayMsg}) ->
    case Lev >= 80 orelse VipLev >= 4 of
        true -> ok;
        _ ->
            case is_cn(SayMsg) of
                true when byte_size(SayMsg) > 10 ->
                    Now = date:unixtime(),
                    case get(say_last_key) of
                        {Time, _N, SayMsg} when Now - Time > 3600 ->
                            put(say_last_key, {Now, 1, SayMsg}),
                            ok;
                        {_Time, N, SayMsg} when N >= 3 ->
                            erase(say_last_key),
                            ?INFO("~ts重复同一个信息多次 自动禁言30分:~ts", [Role#role.name, SayMsg]),
                            log:save(report, {Role, util:fbin("重复发送相似信息多次，自动禁言30分钟:~ts", [SayMsg])}),
                            var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), Now + ?minu_s(30)}),
                            {send_self, <<>>, Role#role{banned_time = Now + ?minu_s(30)}};
                        {Time, N, SayMsg} ->
                            put(say_last_key, {Time, N + 1, SayMsg}),
                            {send_self, <<>>, Role};
                        {_TIme, _, LastMsg} ->
                            put(say_last_key, {Now, 1, SayMsg}),
                            case check_similar(LastMsg, SayMsg) of
                                true ->  {send_self, <<>>, Role};
                                false -> ok
                            end;
                        _ ->
                            put(say_last_key, {Now, 1, SayMsg}),
                            ok
                    end;
                _ ->
                    ok
            end
    end;
do_check_speak(repeak2, Role = #role{id = RoleId, lev = Lev, m_vip = #m_vip{lev = VipLev}}, Map = #{msg := SayMsg1}) ->
    SayMsg2 = maps:get(msg3, Map, undefined),
    SayMsg = util:if_true(SayMsg2 == undefined, SayMsg1, SayMsg2),  %% 有去除表情的话就用去除表情的那份
    case Lev >= say_data:const(say_repeak_lev) orelse VipLev >= say_data:const(say_repeak_vip) of
        true -> ok;
        _ ->
            SizeLimit = say_data:const(say_string_length),
            SizeLength = string_util:utf8_len(SayMsg) * 3,
            Now = date:unixtime(),
            case get(say_last_msg) of
                {Time, SayMsgL} ->
                    case Now - Time > ?minu_s(say_data:const(say_repeak_span)) of
                        true ->
                            put(say_last_msg, {Now, [SayMsg]}),
                            ok;
                        _ ->
                            case lists:member(SayMsg, SayMsgL) of
                                true ->
                                    {send_self, <<>>, Role};
                                _ ->
                                    case SizeLength > SizeLimit andalso check_similar_lists(SayMsgL, SayMsg) of
                                        true ->
                                            erase(say_last_msg),
                                            log:save(report, {Role, util:fbin("重复发送相似信息多次，自动禁言~w小时:~ts", [say_data:const(say_repeak_time), SayMsg])}),
                                            ?INFO("~ts重复发送相似信息多次，自动禁言~w小时:~ts", [Role#role.name, say_data:const(say_repeak_time), SayMsg]),
                                            var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), Now + ?hour_s(say_data:const(say_repeak_time))}),
                                            {send_self, <<>>, Role#role{banned_time = Now + ?hour_s(say_data:const(say_repeak_time))}};
                                        false ->
                                            put(say_last_msg, {Now, [SayMsg | SayMsgL]}),
                                            ok
                                    end
                            end
                    end;
                _ ->
                    put(say_last_msg, {Now, [SayMsg]}),
                    ok
            end
    end;
do_check_speak(freqcy, Role = #role{id = RoleId, m_vip = #m_vip{lev = VipLev}}, Data) ->
    case VipLev >= 2 of
        true -> ok;
        false ->
            case maps:get(to_rid, Data, undefined) of
                ToRid when is_tuple(ToRid) ->
                    Num = case VipLev > 0 of
                              true -> 8;
                              _ -> 5
                          end,
                    Now = date:unixtime(),
                    {Time, Ids} = case get(say_freqcy) of
                                      {TmpTime, TmpIds} -> {TmpTime, TmpIds};
                                      _ -> {Now, []}
                                  end,
                    case Now - Time < 3600 of
                        true ->
                            NewIds = [ToRid | lists:delete(ToRid, Ids)],
                            case length(NewIds) > Num of
                                false ->
                                    put(say_freqcy, {Time, NewIds}),
                                    ok;
                                true ->
                                    erase(say_freqcy),
                                    Hour = 48,
                                    log:save(report, {Role, util:fbin("在1小时内私聊人数超过:~w人, 自动禁言~w小时Ids:~w", [Num, Hour, NewIds])}),
                                    ?INFO("~ts在1小时内私聊人数超过:~w人, 自动禁言~w小时Ids:~w", [Role#role.name, Num, Hour, NewIds]),
                                    var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), Now + ?minu_s(Hour)}),
                                    {send_self, <<>>, Role#role{banned_time = Now + ?minu_s(Hour)}}
                            end;
                        false ->
                            put(say_freqcy, {Now, [ToRid]}),
                            ok
                    end;
                _ -> ok
            end
    end;
do_check_speak(ad2, Role = #role{id = RoleId, platform = PlatForm, lev = Lev, m_vip = #m_vip{lev = VipLev}}, #{msg := SayMsg}) ->
%%    case Lev >= 80 orelse VipLev >= 4 of
%%        true -> ok;
%%        _ ->
    case (Lev >= 80 orelse VipLev >= 4) andalso (PlatForm == <<"9377">> orelse PlatForm == <<"9377ios">>) of
        true -> ok;
        _ ->
            case unicode:characters_to_list (SayMsg) of %%二进制形式转换成列表
                Msg when is_list(Msg) ->
                    {Flag, BanWord1, BanWord2} =
                        case get(chat_compile) of
                            {?chat_compile_ver, Compile1, Compile2} when is_list(Compile1) andalso is_list(Compile2) ->
                                {Flag1, MatchWord1} = banned_check_by_type(Compile2, Msg, match_any),
                                {Flag2, MatchWord2} = banned_check_by_type(Compile1, Msg, match_three),
                                {Flag1 orelse Flag2, MatchWord1, MatchWord2};
                            _ ->
                                {Ver, Compile1, Compile2} = make_compile(),
                                put(chat_compile, {Ver, Compile1, Compile2}),
                                {Flag1, MatchWord1} = banned_check_by_type(Compile2, Msg, match_any),
                                {Flag2, MatchWord2} = banned_check_by_type(Compile1, Msg, match_three),
                                {Flag1 orelse Flag2, MatchWord1, MatchWord2}
                        end,
                    case Flag of
                        false -> ok;
                        _ ->
%%                    log:chat(Role, Channel, <<>>, SayMsg, []),
                            log:save(report, {Role, util:fbin("发放了敏感词信息 自动禁言: ~ts 一次关键词: ~ts  三次关键词: ~ts", [SayMsg, BanWord1, BanWord2])}),
                            ?INFO("~ts发放了敏感词信息 自动禁言: ~ts 一次关键词: ~ts  三次关键词: ~ts", [Role#role.name, SayMsg, BanWord1, BanWord2]),
                            var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因发言涉及敏感词汇而被禁言，%s后解禁"), date:unixtime() + ?minu_s(30)}),
                            {false, ?T("消息含有敏感字词"), Role#role{banned_time = date:unixtime() + ?minu_s(30)}}
                    end;
                _ ->
                    {false, ?T("消息含有敏感字词")}
            end
    end;
do_check_speak(space, Role = #role{lev = Lev, m_vip = #m_vip{lev = VipLev}}, #{msg2 := SayMsg}) ->
    case Lev >= 80 orelse VipLev >= 4 of
        %%　true -> ok;
        _ ->
            Space = ["([习刁X进近今禁斤尽大主胖守夶平评坪萍呯玶泙岼屏大席胖政彭媛].*){2,}", "([\s].*){2}", "([\\dⅠⅡⅢⅣⅤⅥⅦⅧⅨⅩⅪⅫⅰⅱⅲⅴⅵⅶⅷⅸⅹ⒈⒉⒊⒋⒌⒍⒎⒏⒐⒑⒒⒓⒔⒕⒖⒗⒘⒙⒚⒛㈠㈡㈢㈣㈤㈥㈦㈧㈨㈩⑴⑵⑶⑷⑸⑹⑺⑻⑼⑽⑾⑿⒀⒁⒂⒃⒄⒅⒆⒇①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑭⑮⑯⑰⑱⑲⑳零壹贰叁肆伍陆柒捌玖一二三四五六七八九１２３４５６７８９０oO〇lIi丨Qq扣抠秋叩啾群裙].*){5}"],
            Compile = [re:compile(H, [unicode, ungreedy]) || H <- Space],
            case unicode:characters_to_list (SayMsg) of %%二进制形式转换成列表
                Msg when is_list(Msg) ->
                    {Flag, _} = banned_check_any(Compile, Msg),
                    case Flag of
                        false -> ok;
                        _ ->
%%                    log:chat(Role, Channel, <<>>, SayMsg, []),
                            {send_self, <<>>, Role}
                    end;
                _ ->
                    {false, ?T("消息含有敏感字词")}
            end
    end;
do_check_speak(ban_word, #role{lev = Lev, m_vip = #m_vip{lev = VipLev}}, #{from := sys, msg2 := SayMsg}) ->  %% 特殊处理系统消息（录像分享等）
    case Lev >= 80 orelse VipLev >= 4 of
        true -> ok;
        _ ->
            Space = ["([毛习胡袭刁X进近今禁斤尽大主胖守夶平评坪萍呯玶泙岼屏大席胖政吴帮邦国过瘟搵揾韫家嘉假伽茄寳甲假庆青林琳礼李理磕克墙强彭媛].*){2,}"],
            Compile = [re:compile(H, [unicode, ungreedy]) || H <- Space],
            case unicode:characters_to_list (SayMsg) of %%二进制形式转换成列表
                Msg when is_list(Msg) ->
                    {Flag, _} = banned_check_any(Compile, Msg),
                    case Flag of
                        false -> ok;
                        _ ->
%%                    log:chat(Role, Channel, <<>>, SayMsg, []),
                            {false, <<>>}
                    end;
                _ ->
                    {false, ?T("消息含有敏感字词")}
            end
    end;
do_check_speak(ban_word, _Role, #{msg2 := SayMsg}) ->
    Space = ["([毛习胡袭刁X进近今禁斤尽大主胖守夶平评坪萍呯玶泙岼屏大席胖政吴帮邦国过瘟搵揾韫家嘉假伽茄寳甲假庆青林琳礼李理磕克墙强彭媛].*){2,}"],
    Compile = [re:compile(H, [unicode, ungreedy]) || H <- Space],
    case unicode:characters_to_list (SayMsg) of %%二进制形式转换成列表
        Msg when is_list(Msg) ->
            {Flag, _} = banned_check_any(Compile, Msg),
            case Flag of
                false -> ok;
                _ ->
%%                    log:chat(Role, Channel, <<>>, SayMsg, []),
                    {false, <<>>}
            end;
        _ ->
            {false, ?T("消息含有敏感字词")}
    end;
do_check_speak(voice, Role = #role{id = RoleId, lev = Lev, m_vip = #m_vip{lev = VipLev}}, Args = #{channel := Channel}) ->
    Len = maps:get(len, Args, 0),
    Key = {say_cont_acc_channel, Channel},
    sys_env:set(Key, RoleId),
    case Lev >= 80 orelse VipLev >= 4 orelse Len =:= 0 orelse lists:member(Channel, [?say_channel_guild, ?say_channel_private, ?say_channel_team]) of
        true -> ok; 
        _ ->  
            case sys_env:get(Key) of 
                RoleId ->
                    put(Key, util:get(Key, 0) + 1),
                    case get(Key) > 8 of 
                        true ->
                            log:save(report, {Role, util:fbin("同一频道内连续个人语音~w次", [get(Key)])}),
                            ?INFO("~ts同一频道内连续个人语音~w次:~w", [Role#role.name, get(Key), Channel]),
                            var:set_role_var(RoleId, other, ?var_role_ban_reason, {?T("您因频繁发言而被禁言，%s后解禁"), date:unixtime() + ?minu_s(60)}),
                            {send_self, <<>>, Role#role{banned_time = date:unixtime() + ?minu_s(60)}};
                        _ ->
                            ok 
                    end;
                _ ->
                    put(Key, 1),
                    ok
            end
    end;
do_check_speak(sign, Role = #role{id = {Rid,SrvId}, lev = Lev, m_vip = #m_vip{lev = 0}}, #{sign := Sign, channel := Channel, len := Len, origin_msg := Msg}) when Lev < 80 ->
    case util:md5(lists:concat([Rid,?b2l(SrvId),Channel, Len, ?b2l(Msg), "____"])) of 
        Sign -> ok;
        _Tick ->
            ?ERR("角色[~ts]发送信息失败,sign_error:~ts", [Role#role.name, Msg]),
            {send_self, <<>>, Role}
    end;
do_check_speak(sign, _Role, _Data) ->
    ok;
%% 相类似
do_check_speak(_Label, _Role, _Data) ->
    ?ERR("未处理聊天判断类型：~w", [_Label]),
    {false, ?T("信息发送失败")}.

%% 中文判断
is_cn(<<H:8, _Rest/binary>>) when H > 127 -> true;
is_cn(<<_H:8, Rest/binary>>) -> is_cn(Rest);
is_cn(_) -> false.

check_similar_lists(LastMsgL, SayMsg) ->
    Len = length([1 ||LastMsg <- LastMsgL, check_similar(LastMsg, SayMsg)]),
    Len >= say_data:const(say_repeak_num) - 1.

%% @doc 相类似判断
%% check_similar(_Msg1, Msg2) when byte_size(Msg2) < 10 ->
%%     false;
check_similar(Msg1, Msg2) when byte_size(Msg2) >= 10 andalso abs(byte_size(Msg1) - byte_size(Msg2)) < 20 ->
    S1 = unicode:characters_to_list(Msg1),
    S2 = unicode:characters_to_list(Msg2),
    case is_list(S1) andalso is_list(S2) of
        true ->
            S = S2 -- S1,
            N2 = length(S2),
            N = length(S),
            Degree = util:round(((N2 - N) / N2) * 100),
            ?DEBUG("msg1=~w msg2=~w diff=~w =~w", [S1, S2, S, (N2 - N) / N2]),
            Degree >= say_data:const(say_repeak_similar);
        _ ->
            false
    end;
check_similar(_Msg1, _Msg2) ->
    false.

mention(<<"<div href=atpeople srvid="/utf8, Bin/binary>>, Channel, SenderInfo) when Channel =:= ?say_channel_world
    orelse Channel =:= ?say_channel_guild orelse Channel =:= ?say_channel_cross orelse Channel =:= ?say_channel_team->
    case do_mention_srv(Bin, <<>>) of
        {SrvId, Rest} ->
            mention(Rest, Channel, SenderInfo, SrvId);
        _ ->
            ok
    end;
mention(_, _, _) -> ok.

mention(<<"@"/utf8, Bin/binary>>, Channel, SenderInfo, SrvId)->
    N = case ets:lookup(say_mention, Channel) of
            [{_, N1}] when is_integer(N1)->
                N1;
            _ ->
                0
        end,
    case do_mention(Bin, <<>>, ?role_name_max_len) of
        Name when is_bitstring(Name) ->
            Now = date:unixtime(),
            ets:insert(say_mention, {Channel, N + 1}),
            ets:insert(say_mention, {{Channel, Name}, N, Now, SenderInfo}),
            ets:match_delete(say_mention, [{{'_', '$1', '_', '_'}, [{'<', '$1', N - 10}], [true]}]),
            case role_query:conn_pid(by_name, Name, SrvId) of
                {ok, Pid} ->
                    role:pack_send(Pid, 12767, SenderInfo),
                    notice_below:send_mention(Pid, SenderInfo);
                _ ->
                    ok
            end;
        _ ->
            ok
    end;
mention(_, _, _, _) -> ok.

%% 匹配被@名字
do_mention(_Bin, Body, Num) when Num < 0 ->
    Body;
do_mention(<<>>, _Body, _Num) ->
    false;
do_mention(Bin, Body, 0) ->
    {Word, _Rest} = string_util:get_word(Bin),
    case Word of
        <<" ">> ->
            Body;
        _ ->
            false
    end;
do_mention(Bin, Body,  Num) ->
    {Word, Rest} = string_util:get_word(Bin),
    NLen = string_util:string_width(Word),
    case Word of
        <<" ">> ->
            do_mention(Rest, Body, -1);
        _ ->
            do_mention(Rest, <<Body/binary, Word/binary>>, Num - NLen)
    end.

%% 匹配被@服务器Id
do_mention_srv(<<>>, _) ->
    false;
do_mention_srv(Bin, Body) ->
    {Word, Rest} = string_util:get_word(Bin),
    case Word of
        <<">">> ->
            {Body, Rest};
        _ ->
            do_mention_srv(Rest, <<Body/binary, Word/binary>>)
    end.

%% @doc 重登发送艾特
-spec re_mention(#role{}) -> ok.
re_mention(Role) ->
    Now = date:unixtime(),
    re_mention([?say_channel_world, ?say_channel_guild, ?say_channel_team], Now, Role).

re_mention([], _Now, _Role) ->
    ok;
re_mention([ Channel | Rest], Now, Role) ->
    do_re_mention(Channel, Now, Role),
    re_mention(Rest, Now, Role).

do_re_mention(Channel, Now, Role = #role{name = Name}) ->
    AllN = case ets:lookup(say_mention, Channel) of
            [{_, N1}] when is_integer(N1)->
                N1;
            _ ->
                0
        end,
    case ets:lookup(say_mention, {Channel, Name}) of
        [{_, N, OldTime, SenderInfo}] when AllN - N =< 20
            andalso Now - OldTime =< ?minu_s(60) ->
            role:pack_send(Role, 12767, SenderInfo);
        _ ->
            ok
    end;
do_re_mention(_, _, _) -> ok.

%% @doc 已读提到信息
-spec read_mention(#role{}, pos_integer()) -> true.
read_mention(#role{name = Name}, Channel) ->
    ets:delete(say_mention, {Channel, Name}).

%% 去除艾特信息，防被过滤
replace_mention(Msg = <<"<div href=atpeople srvid="/utf8, Bin/binary>>) ->
    case do_mention_srv(Bin, <<>>) of
        {_, <<"@"/utf8, NBin/binary>>} ->
            case do_mention(NBin, <<>>, ?role_name_max_len) of
                Name when is_bitstring(Name) ->
                    Size = byte_size(Name),
                    case NBin of
                        <<_T:Size/binary, " "/utf8, "</div>"/utf8, Rest/binary>> ->
                            {<<"@"/utf8, Name/binary, Rest/binary>>, <<Rest/binary>>, true};
                        _ ->
                            {Msg, Msg, false}
                    end;
                _ ->
                    {Msg, Msg, false}
            end;
        _ ->
            {Msg, Msg, false}
    end;
replace_mention(Msg = <<"<div fontcolor="/utf8, _C:7/binary ," href="/utf8, Bin/binary>>) ->  %% 过滤道具分享的前置
    case do_mention_srv(Bin, <<>>) of
        {_, NBin} -> {NBin, NBin, false};
        _ -> {Msg, Msg, false}
    end;
replace_mention(Bin) ->
    {Bin, Bin, false}.

%% 表情的符号是#XX，过滤此处数字
replace_emoji(<<>>, NewMsg) ->
    NewMsg;
replace_emoji(<<"#"/utf8, H1:8, H2:8, H3:8, Rest/binary>>, NewMsg) when
    (H1 >= $0 andalso H1 =< $9) andalso (H2 >= $0 andalso H2 =< $9) andalso (H3 >= $0 andalso H3 =< $9) ->  %% 假如连续三个是数字，则不是表情
    replace_emoji(Rest, <<NewMsg/binary, "#"/utf8, H1, H2, H3>>);
replace_emoji(<<"#"/utf8, H1:8, H2:8, Rest/binary>>, NewMsg) when (H1 >= $0 andalso H1 =< $9) andalso (H2 >= $0 andalso H2 =< $9) ->  %% 说明#号接下来两个都是数字，要判断是不是表情
    H = binary_to_integer(<<H1, H2>>),
    case H >= 1 andalso H =< 57 of  %% 现有的表情是 #1~#57
        true ->
            replace_emoji(Rest, NewMsg);
        _ ->
            replace_emoji(Rest, <<NewMsg/binary, "#"/utf8, H1, H2>>)
    end;
replace_emoji(<<"#"/utf8, H1:8, Rest/binary>>, NewMsg) when (H1 >= $0 andalso H1 =< $9) ->  %% 说明#号接下来一个都是数字，要判断是不是表情
    H = binary_to_integer(<<H1>>),
    case H >= 1 andalso H =< 57 of  %% 现有的表情是 #1~#57
        true ->
            replace_emoji(Rest, NewMsg);
        _ ->
            replace_emoji(Rest, <<NewMsg/binary, "#"/utf8, H1>>)
    end;
replace_emoji(<<H:8, Rest/binary>>, NewMsg) when H =< 127 -> replace_emoji(Rest, <<NewMsg/binary, H>>); %% ASCII
replace_emoji(<<H:8, B:1, Rest/binary>>, NewMsg) when H >= 192, H =< 223 -> replace_emoji(Rest, <<NewMsg/binary, H, B>>);   %% 2位
replace_emoji(<<H:8, B:2, Rest/binary>>, NewMsg) when H >= 224, H =< 239 -> replace_emoji(Rest, <<NewMsg/binary, H, B>>);   %% 3位
replace_emoji(<<H:8, B:3, Rest/binary>>, NewMsg) when H >= 240, H =< 247 -> replace_emoji(Rest, <<NewMsg/binary, H, B>>);   %% 4位
replace_emoji(<<H:8, B:4, Rest/binary>>, NewMsg) when H >= 248, H =< 251 -> replace_emoji(Rest, <<NewMsg/binary, H, B>>);   %% 5位
replace_emoji(<<H:8, B:5, Rest/binary>>, NewMsg) when H >= 252, H =< 253 -> replace_emoji(Rest, <<NewMsg/binary, H, B>>);   %% 6位
replace_emoji(<<H:8, Rest/binary>>, NewMsg) -> replace_emoji(Rest, <<NewMsg/binary, H>>).

%% 跨服获取聊天历史信息
-spec say_history(role_id()) -> #say_history{}.
say_history(RoleId) ->
    cluster_lib:call(element(2, RoleId), ?MODULE, lookup_say_history, [RoleId]).

%% 获取聊天历史信息
-spec lookup_say_history(role_id()) -> #say_history{}.
lookup_say_history(RoleId) ->
    case ets:lookup(say_history, RoleId) of
        [SH = #say_history{}] ->
            SH;
        _ ->
            #say_history{id = RoleId}
    end.

%% 插入聊天历史信息
insert_say_history(RoleId, {Channel, SayMsg}) when Channel =:= ?say_channel_cross orelse Channel =:= ?say_channel_world orelse Channel == ?say_channel_province ->
    Now = date:unixtime(),
    NewSayHistory = case ets:lookup(say_history, RoleId) of
        [SH = #say_history{lists = L}] ->
            L1 = L ++ [{Channel, SayMsg}],
            NewL = case length(L1) > 5 of
                       true -> %% 限制最大保存记录数
                           [_ | L2] = L1,
                           L2;
                       _ -> L1
                   end,
            SH#say_history{clear_time = Now + ?day_s(1), lists = NewL};
        _ ->
            #say_history{id = RoleId, clear_time = Now + ?day_s(1), lists = [{Channel, SayMsg}]}
    end,
    ets:insert(say_history, NewSayHistory),
    ok;
insert_say_history(_, _) -> skip.

%% 举报禁言
-spec silent(role_id(), bitstring(), pos_integer(), role_id()) -> ok.
silent(TargetId = {TarRid, TarSrvId}, TargetName, TargetVipLev, RoleId) ->
    NewRec = #violators_record{lists = NewL} =
        case ets:lookup(violators_record, TargetId) of
            [RecT = #violators_record{lists = L}] -> RecT#violators_record{name = TargetName, lists = [RoleId | L]};
            _ -> #violators_record{id = TargetId, name = TargetName, lists = [RoleId]}
    end,
    BanCount = case [Count || {NeedVip, Count} <- role_career_data:get_const(role_reported_vip_limit), TargetVipLev =< NeedVip] of
                   BanCountL = [_ | _] -> lists:min(BanCountL);
                   _ -> 999
               end,
    case length(NewL) >= BanCount of
        true -> %% 禁言
            TimeOut = date:unixtime() + ?hour_s(2),
            case role_query:pid(by_id, {TarRid, TarSrvId}) of
                {ok, RPid} ->
                    role:apply(async, RPid, {fun(R) ->
                        var:set_role_var(TargetId, other, ?var_role_ban_reason, {?T("您因触犯禁言规则而被禁言，%s后解禁"), TimeOut}),
                        {sync, R#role{banned_time = TimeOut}}
                    end, []});
                _ ->
                    Sql = "update role set banned_time = ? where rid=? and srv_id=?",
                    var:set_role_var(TargetId, other, ?var_role_ban_reason, {?T("您因触犯禁言规则而被禁言，%s后解禁"), TimeOut}),
                    db:execute(Sql, [TimeOut, TarRid, TarSrvId])
            end,
            ?INFO("~ts被多人举报禁言2小时", [TargetName]),
            log:save(report, {#{id => TarRid, srv_id => TarSrvId, name => TargetName}, util:fbin("VIP~w被多人举报封禁2小时", [TargetVipLev])}),
            cluster_lib:cast(all, say_mgr, info, [{del_say, {TarRid, TarSrvId}}]),
            ets:insert(violators_record, #violators_record{id = TargetId, name = TargetName});
        _ ->
            ets:insert(violators_record, NewRec)
    end,
    ok;
silent(_, _, _, _) -> ok.

%% 若关键字匹配三次，才禁言
banned_check_by_type(Compile, Msg, match_three) ->
    banned_check(Compile, Msg);
%% 若关键字匹配一次，就禁言
banned_check_by_type(Compile, Msg, match_any) ->
    banned_check_any(Compile, Msg).

banned_check(Compile, Msg) ->
    List = case get(three_banned) of
              ListT when is_list(ListT) ->    %% 七句话里面中三次就被禁言
                  ListT;
              _ -> []
          end,
    Num = length([1 || 1 <- List]),
    banned_check(Compile, Msg, List, Num, <<>>).
banned_check([_ | _T], _Msg, _List, Num, BanWord) when Num >= 3 ->
    erase(three_banned),
    {true, BanWord};
banned_check([], _Msg, List, Num, BanWord) ->
    case Num >= 3 of
        true ->
            erase(three_banned),
            {true, BanWord};
        false ->
            L = [0|List],
            NewL = case length(L) > 7 of
                       true ->
                           [_ | L2] = L,
                           L2;
                       _ -> L
                   end,
            put(three_banned, NewL),
            {false, BanWord}
    end;
banned_check([{ok, Re} | T], Msg, List, Num, BanWord) ->
    case re:run(Msg, Re, [{capture, first, list}]) of
        {match, Word} ->
            L = [1|List],
            NewL = case length(L) > 7 of
                       true ->
                           [_ | L2] = L,
                           L2;
                       _ ->
                           L
                   end,
            put(three_banned, NewL),
            NewMsg = util:fbin(?T("~ts"), Word),
            NewBanWord = <<BanWord/binary, "|"/utf8, NewMsg/binary>>,
            banned_check(T, Msg, NewL, Num + 1, NewBanWord);
        _ ->
            banned_check(T, Msg, List, Num, BanWord)
    end;
banned_check([_ | T], Msg, List, Num, BanWord) ->
    banned_check(T, Msg, List, Num, BanWord).

banned_check_any([], _Msg) ->
    {false, <<>>};
banned_check_any([{ok, Re} | T], Msg) ->
    case re:run(Msg, Re, [{capture, first, list}]) of
        {match, Word} ->
            {true, util:fbin(?T("~ts"), Word)};
        _ ->
            banned_check_any(T, Msg)
    end;
banned_check_any([ _Bad | T ], Msg) ->
    banned_check_any(T, Msg).

make_compile() ->
    {?chat_compile_ver, [re:compile(H, [unicode, ungreedy]) || H <- keyword_list_threed()], [re:compile(Word, [unicode, ungreedy]) || Word <- keyword_list_any()] }.

keyword_list_threed() ->
    ["[妧亓杬元沅员园圆芫远原源Yy].*[包饱保寳堡Bb]", "[银].*[幣]", "[坤砷申伸珅绅神].*[兽獣宠sS瘦]", "[浙伽加珈枷茄＋十].*[Qq扣抠秋叩啾群裙]", "[先铣宪].*[鑽货貨获给給]", "交.*易", "[wvV微威薇围维味为伟魏唯惟伪危幑徽鰴].?[型信形x芯新兴星辛心鑫欣芯薪伈行杏刑荇]", "[百佰白].*[银垠]", "详.*谈", "到.*付", "[时饰溡].*[装妆奘]", "[货貨].*[款窾]", "[冲茺浺忡].*[直植置之]", "[公工宫功攻供弓龚贡共恭宮].*[众种忠中终重钟肿仲锺踵終鐘]"
       , "[副].*[力厘理礼]", "[利李].*[宝鲍]", "[手守授售].*[充茺浺宠]", "[一二三四五六七八九].*[浙折哲]", "[免眠冕俛].*[费霏废肥]", "企[娥鹅]号", "君羊", "[月悦].*卡", "妹.*[只纸子]", "接.*待", "([- _—].*){4}", "清理", "私.?[服福]", "[腻].?了", "[变変變便缏].?[态苔態].?[版板班坂扳]", "托.?太.?多", "[顶頂订鼎].?[级級极纪籍]", "[貴鬼归柜匮].?[镞鏃㵀]", "[冲宠重翀沖虫崇铳种茺浺銃].?[乾浅签铅前千潜淺]", "[大达汏哒].?[话話画花华划滑哗婳華]", "[贼戝賊真好].?[霜塽漺]" ].

keyword_list_any() ->
    ["([ⅠⅡⅢⅣⅤⅥⅦⅧⅨⅩⅪⅫⅰⅱⅲⅴⅵⅶⅷⅸⅹ⒈⒉⒊⒋⒌⒍⒎⒏⒐⒑⒒⒓⒔⒕⒖⒗⒘⒙⒚⒛㈠㈡㈢㈣㈤㈥㈦㈧㈨㈩⑴⑵⑶⑷⑸⑹⑺⑻⑼⑽⑾⑿⒀⒁⒂⒃⒄⒅⒆⒇①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑭⑮⑯⑰⑱⑲⑳零壹贰叁肆伍陆柒捌玖１２３４５６７８９０].*){3}", "[wW萬].*[芫元亓沅员园圆钻鉆砖鑽杬妧]", "淘.*手.*游", "香.*港", "港.*独", "占.*中", "反.*送.*中", "黄.*之.*锋", "中.*环", "五.*星.*红.*旗", "红.*军", "块.*[游逰遊友油蝣].*[戏戯嬉戲]", "[公工宫功攻供弓龚贡共恭宮].*[种忠中终重钟肿仲锺踵終鐘].*[號号壕呺昊毫蚝哠浩]","[聚乐樂楽].*[玩妧抏王元].*[社舍会]","小.?树.?林.?掌.?[游逰遊友油蝣]", "[❶❸❹❺❻❼❽❾\n]"].

check_ban(_Role = #role{id = RoleId, banned_time = BannedTime}) ->
    Now = date:unixtime(),
    case var:get_role_var(RoleId, other, ?var_role_ban_reason, {<<>>, 0}) of
        {Msg, BannedTime} when BannedTime > Now ->
            {Msg, BannedTime};
        _ ->
            ok
    end.
