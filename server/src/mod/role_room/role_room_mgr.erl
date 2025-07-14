%%----------------------------------------------------
%% 粉丝关注管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_room_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_fans_num/1
    ,get_role_rank/1
    ,do_clear_rank/0
]).
-export([
    gm_calc_rank/0
]).
-record(state, {}).
-include("common.hrl").
-include("role_room.hrl").
-include("role.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 手动重新计算排行榜数据
gm_calc_rank() ->
    catch info(gm_calc_rank).

%% @doc 清空排行榜
do_clear_rank() ->
    ets:delete_all_objects(room_rank_info),
    dets:delete_all_objects(room_rank_info).

%% @doc 删除关注信息 单方
-spec get_fans_num(Rid::role_id()) -> pos_integer().
get_fans_num(RoleId) ->
    case catch ets:lookup(room_fans_num, RoleId) of
        [#room_fans_num{fans = Fans} | _] -> Fans;
        _ -> 0
    end.

%% @doc 获取角色排名
-spec get_role_rank(Rid::role_id()) -> pos_integer().
get_role_rank(RoleId) ->
    case catch ets:match_object(room_rank_info, #room_rank_info{id = RoleId, _ = '_'}) of
        [#room_rank_info{rank = Rank} | _] ->
            Rank;
        _ -> 0
    end.


%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% DETS
tab(1) -> c_room_fans_1;
tab(2) -> c_room_fans_2;
tab(3) -> c_room_fans_3;
tab(4) -> c_room_fans_4;
tab(5) -> c_room_fans_5;
tab(N) when N > ?ROOM_FANS_DETS_NUM -> tab(N rem ?ROOM_FANS_DETS_NUM + 1).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 启动个人空间关系dets
open_ets(0) -> ok;
open_ets(N) ->
    TabName = tab(N),
    %% 粉丝关注关系信息
    dets:open_file(TabName, [{file, lists:concat(["./dets/role_room_", N, ".dets"])}, {keypos, #room_fans.myid}, {type, duplicate_bag}]),
    ets:new(TabName, [duplicate_bag, named_table, public, {keypos, #room_fans.myid}]),
    open_ets(N - 1).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),

    %% 统计角色被点赞数量
    dets:open_file(room_fans_num, [{file, "./dets/room_fans_num.dets"}, {keypos, #room_fans_num.id}, {type, set}]),
    ets:new(room_fans_num, [set, named_table, public, {keypos, #room_fans_num.id}]),

    %% 角色粉丝排行榜
    dets:open_file(room_rank_info, [{file, "./dets/room_rank_info.dets"}, {keypos, #room_rank_info.rank}, {type, set}]),
    ets:new(room_rank_info, [set, named_table, public, {keypos, #room_rank_info.rank}]),
    do_init_room_rank_info(),

    ets:from_dets(room_fans_num, room_fans_num),

    put(room_rank_list, ets:tab2list(room_rank_info)),

    put(room_fans_rank_award, erlang:send_after(date:week_next_diff([1], {0, 0, 0}) * 1000, self(), room_fans_rank_award)),

    open_ets(?ROOM_FANS_DETS_NUM),

    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 粉丝数量变化
handle_info({add_fans, RoleId = {Rid, _}, TarRoleId, TarRoleName, Num}, State) ->
    FanseNum = get_fans_num(RoleId),
    NFanseNum = max(0, FanseNum + Num),
    update_room_rank_info(RoleId, NFanseNum),
    update_ets(room_fans_num, #room_fans_num{id = RoleId, fans = NFanseNum}, all),

    role_lib:cast(by_id, RoleId, {role_lib, push_base_info, []}),

    room_feat_mgr:info({role_room_fans_do_feat, RoleId, TarRoleName, NFanseNum}),

    case Num > 0 of
        true ->
            TabName = tab(Rid),
            update_ets(TabName, #room_fans{myid = RoleId, fid = TarRoleId}, all);
        _ ->
            TabName = tab(Rid),
            ets:match_delete(TabName, #room_fans{myid = RoleId, fid = TarRoleId, _ = '_'}),
            dets:match_delete(TabName, #room_fans{myid = RoleId, fid = TarRoleId, _ = '_'})
    end,

    {noreply, State};

%% 粉丝数量变化
handle_info(gm_calc_rank, State) ->
    List = ets:tab2list(room_fans_num),
    Fun = fun(#room_fans_num{id = RoleId, fans = FansNum}, Acc) ->
        update_room_rank_info(RoleId, FansNum),
        Acc
    end,
    lists:foldl(Fun, [], List),
    {noreply, State};

%% 0点更新 判断周一发放奖励
handle_info(room_fans_rank_award, State) ->
    ?INFO("粉丝排行榜发送排名奖励"),
    case erase(room_fans_rank_award) of
        undefined -> skip;
        Timer -> erlang:cancel_timer(Timer)
    end,
    MaxRank = role_career_data:get_const(fan_rewardnumber),
    Now = date:unixtime(),
    OldCdTime = util:get(room_fans_rank_award_cd, 0),
    case Now >= OldCdTime + 10 of
        true ->
            do_send_mail(1, MaxRank),
            ?INFO("粉丝排行榜发送排名奖励完成");
        _ ->
            ?INFO("粉丝排行榜发送排名奖励时cd时间不足")
    end,
    put(room_fans_rank_award_cd, Now),
    put(room_fans_rank_award, erlang:send_after(date:week_next_diff([1], {0, 0, 0}) * 1000, self(), room_fans_rank_award)),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

%% 发放奖励
do_send_mail(Start, Num) when Start > Num -> ok;
do_send_mail(Start, Num) ->
    case catch ets:lookup(room_rank_info, Start) of
        [#room_rank_info{id = Id, rank = Rank} | _] ->
            Awaerds = role_career_data:get_const(fan_rank_reward),
            Content = color:msg(?T("亲爱的冒险者大人：\n     恭喜您在上周的粉丝排行榜中获得了第~ts名，为了展现您受欢迎的程度，特此送上专属头像框一个 \n祝您游戏愉快ヾ（≧∇≦）〃"),
                [{string, {red, Rank}}]),
            {Assets, Items} = format:split_assets_items(Awaerds),
            Mail = {?T("粉丝排行奖励"), Content, Assets, Items, ?T("粉丝排行奖励")},
            mail:send(Id, Mail);
        _ -> skip
    end,
    do_send_mail(Start + 1, Num).

%% @doc 更新竞技排行榜
update_rank(RankInfo = #room_rank_info{id = RoleId, fans_num = FansNum}) -> %% 原来并不在榜上
    RankList = util:get(room_rank_list, []),
    case lists:keyfind(RoleId, #room_rank_info.id, RankList) of
        #room_rank_info{} when FansNum =< 0 ->
            NRankList = lists:keydelete(RoleId, #room_rank_info.id, RankList),
            NewListT = list_util:mkeysort2([{r, #room_rank_info.fans_num}, {s, #room_rank_info.time}], NRankList),
            NewListT2 = do_rand(1, NewListT, []),
            put(room_rank_list, NewListT2),
            update_ets(room_rank_info, NewListT2, reset_all);
        _ when FansNum > 0 ->
            NRankList = lists:keystore(RoleId, #room_rank_info.id, RankList, RankInfo),
            NewListT = list_util:mkeysort2([{r, #room_rank_info.fans_num}, {s, #room_rank_info.time}], NRankList),
            NewListT2 = do_rand(1, NewListT, []),
            {NewList3, _} = list_util:split(300, NewListT2),
            put(room_rank_list, NewList3),
            update_ets(room_rank_info, NewList3, reset_all);
        _ ->
            ok
    end.

do_rand(_, [], L) ->
    lists:reverse(L);
do_rand(N, [Data|List], L) ->
    NewData = Data#room_rank_info{rank = N},
    do_rand(N + 1, List, [NewData | L]).

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 转换为空间排行数据
update_room_rank_info(RoleId, NFanseNum) ->
    case role_robot:get_role(RoleId) of
        {ok, #role_robot{face_id = FaceId, lev = Lev, name = Name, avatar_bid = AvatarBid, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile}} ->
            RoomRankInfo = #room_rank_info{id = RoleId, lev = Lev, name = Name, face = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, time = date:unixtime(), fans_num = NFanseNum, look_id = LookId},
            update_rank(RoomRankInfo);
        _ -> ok
    end.

%%版本转换角色粉丝排行榜
do_init_room_rank_info() ->
    %%版本转换
    case dets:first(room_rank_info) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(room_rank_info,
                fun(C) ->
                    case role_room_ver:do_room_rank_info(C) of
                        {false, Reason} ->
                            ?ERR("角色粉丝排行榜数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            ets:insert(room_rank_info, NewC),
                            dets:insert(room_rank_info, NewC),
                            continue
                    end
                end
            )
    end.
