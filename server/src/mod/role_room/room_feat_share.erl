%%----------------------------------------------------
%% 个人空间分享模块
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_feat_share).
-export([
    badges_share/3
    ,look_badges_share/2
    ,feat_share/3
    ,look_feat_share/2
    ,honor_share/2
    ,look_honor_share/2
    ,grow_share/2
    ,look_grow_share/4
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").
-include("quest.hrl").

%% 徽章分享
-spec badges_share(#role{}, pos_integer(), pos_integer()) -> ok.
badges_share(Role = #role{lev = Lev, m_room = #m_room{honor_badges = Honors}}, Id, Channel) ->
    case Lev >= 10 of
        false -> {false, ?T("等级不足10级")};
        _ ->
            case role_misc:check_cd(room_feat_badges_share, 10000) of
                true ->
                    case lists:keyfind(Id, #room_honor_badges.id, Honors) of
                        #room_honor_badges{id = Id, time = Time} ->
                            ShareData = {Id, Time},
                            ShareId = say_mgr:add_cache(ShareData),
                            Msg = util:format_ex(?T("大家看看我这个徽章如何？~s"),
                                [color:format({share_badges, {Id, ShareId}})]),
                            case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                                {false, Msg1} -> {false, Msg1};
                                {false, Msg2, _} -> {false, Msg2};
                                _ -> ok
                            end;
                        _ ->
                            {false, ?T("该徽章未激活")}
                    end;
                _ ->
                    {false, ?T("分享过于频繁...")}
            end
    end.

%% 查看分享的徽章信息
-spec look_badges_share(binary(), pos_integer()) -> ok.
look_badges_share(SrvId, ShareId) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [ShareId]) of
        {ok, {Id, Time}} -> role:pack_send(25816, {Id, Time, ShareId});
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

%% 成就分享
-spec feat_share(#role{}, pos_integer(), pos_integer()) -> ok.
feat_share(Role = #role{lev = Lev, m_room_feat = #m_room_feat{doing = DoLists, finish = Finish}}, Id, Channel) ->
    case Lev >= 10 of
        false -> {false, ?T("等级不足10级")};
        _ ->
            case role_misc:check_cd(room_feat_feat_share, 10000) of
                true ->
                    case lists:keyfind(Id, 1, Finish) of
                        {Id, Time} ->
                            ShareData = {Id, Time},
                            ShareId = say_mgr:add_cache(ShareData),
                            Msg = util:format_ex(?T("太开心了，终于完成~s这个历练任务了"),
                                [color:format({share_room_feat, {Id, ShareId}})]),
                            case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                                {false, Msg1} -> {false, Msg1};
                                {false, Msg2, _} -> {false, Msg2};
                                _ -> ok
                            end;
                        _ ->
                            case lists:keyfind(Id, #quest.id, DoLists) of
                                #quest{finish = IsFinish} when IsFinish > 0 ->
                                    ShareData = {Id, date:unixtime()},
                                    ShareId = say_mgr:add_cache(ShareData),
                                    Msg = util:format_ex(?T("太开心了，终于完成~s这个历练任务了"),
                                        [color:format({share_room_feat, {Id, ShareId}})]),
                                    case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                                        {false, Msg1} -> {false, Msg1};
                                        {false, Msg2, _} -> {false, Msg2};
                                        _ -> ok
                                    end;
                                _ ->
                                    {false, ?T("该成就未完成")}
                            end
                    end;
                _ ->
                    {false, ?T("分享过于频繁...")}
            end
    end.

%% 查看分享的成就信息
-spec look_feat_share(binary(), pos_integer()) -> ok.
look_feat_share(SrvId, ShareId) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [ShareId]) of
        {ok, {Id, Time}} -> role:pack_send(25818, {Id, Time, ShareId});
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

%% 成就分享
-spec honor_share(#role{}, pos_integer()) -> ok.
honor_share(Role = #role{lev = Lev, m_room = #m_room{honor_badges = L, honor_point = Point}}, Channel) ->
    case Lev >= 10 of
        false -> {false, ?T("等级不足10级")};
        _ ->
            case role_misc:check_cd(room_feat_honor_share, 10000) of
                true ->
                    Num = length(L),
                    ShareData = {Point, Num},
                    ShareId = say_mgr:add_cache(ShareData),
                    Msg = util:format_ex(?T("看看我这波徽章收集是什么水平~s"),
                        [color:format({share_room_honor, {Point, ShareId}})]),
                    case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                        {false, Msg1} -> {false, Msg1};
                        {false, Msg2, _} -> {false, Msg2};
                        _ -> ok
                    end;
                _ ->
                    {false, ?T("分享过于频繁...")}
            end
    end.

%% 查看分享的成就信息
-spec look_honor_share(binary(), pos_integer()) -> ok.
look_honor_share(SrvId, ShareId) ->
    case cluster_lib:call(SrvId, say_mgr, get_cache, [ShareId]) of
        {ok, {Point, Num}} -> role:pack_send(25820, {Point, Num, ShareId});
        _ ->
            notice:alert(?T("分享已过期")),
            ok
    end.

%% 成长之路分享
-spec grow_share(#role{}, pos_integer()) -> ok.
grow_share(Role = #role{lev = Lev, m_room_grow = #m_room_grow{info = _L}}, Channel) ->
    case Lev >= 10 of
        false -> {false, ?T("等级不足10级")};
        _ ->
            case role_misc:check_cd(room_grow_share, 10000) of
                true ->
%%                    ShareData = L,
%%                    ShareId = say_mgr:add_cache(ShareData),
                    Msg = util:format_ex(?T("看看我的成长之路~s"),
                        [color:format({share_room_grow, {0}})]),
                    case say:speak(Role, #{from => sys, channel => Channel, len => 0, msg => Msg}) of
                        {false, Msg1} -> {false, Msg1};
                        {false, Msg2, _} -> {false, Msg2};
                        _ -> ok
                    end;
                _ ->
                    {false, ?T("分享过于频繁...")}
            end
    end.

%% 查看分享的成长之路信息
-spec look_grow_share(binary(), pos_integer(), pos_integer(), pos_integer()) -> ok.
look_grow_share(#role{id = Id, m_room_grow = #m_room_grow{info = Info}}, Id = {Rid, SrvId}, Start0, Num) ->
    Len = length(Info),
    Start = util:check_range(Start0, 1, max(1,Len)),
    NInfo = util:if_true(Start0 == 0, Info, lists:reverse(Info)),  %% 如果开始是0，则倒叙取
    PushList = lists:sublist(NInfo, Start, Num),
    role:pack_send(25832, {Rid, SrvId, Start0, Num, Len, PushList});
look_grow_share(_Role, Id = {Rid, SrvId}, Start0, Num) ->
    case role_robot:get_role(Id) of
        {ok, #role_robot{grow_info = Info}} ->
            Len = length(Info),
            Start = util:check_range(Start0, 1, max(1,Len)),
            NInfo = util:if_true(Start0 == 0, Info, lists:reverse(Info)),  %% 如果开始是0，则倒叙取
            PushList = lists:sublist(NInfo, Start, Num),
            role:pack_send(25832, {Rid, SrvId, Start0, Num, Len, PushList});
        _ ->
            skip
    end.
