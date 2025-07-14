%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 个性设置进程
%%% @end
%%% Created : 15 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(profile_mgr).

-behaviour(gen_server).

%% API
-export([
         start_link/0
         ,async_add/2
         ,async_add/3
         ,async_del/2
         ,lookup/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("avatar.hrl").
-include("say.hrl").
-include("honor.hrl").
-include("profile.hrl").

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-record(state, {}).

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 启动进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc 异步添加
-spec async_add(RoleId :: tuple(), [#profile_add{}]) -> ok.
async_add(RoleId = {_Rid, _SrvId}, AddList) ->
    Data = [#{role_id => RoleId, add_list => AddList}],
    gen_server:cast(?MODULE, {add, Data}),
    ok.

-spec async_add(RoleId :: tuple(), Mod :: atom(), Bid :: integer()) -> ok.
async_add(RoleId, Mod, Bid) ->
    async_add(RoleId, Mod, Bid, #{}).

-spec async_add(RoleId :: tuple(), Mod :: atom(), Bid :: integer(), Ext :: map()) -> ok.
async_add(RoleId, Mod, Bid, Ext) ->
    ProfileAdd = profile:make_profile_add(Mod, Bid, Ext),
    async_add(RoleId, [ProfileAdd]).

cast_add([]) -> ok;
cast_add([H | Rest]) ->
    cast_add(H),
    cast_add(Rest);
cast_add(#{role_id := RoleId, add_list := InfoL}) ->
    case lookup(RoleId) of
        [Reward = #profile_reward{add_list = AddList}] ->
            NewAddL = init_info(InfoL, AddList),
            NewReward = Reward#profile_reward{add_list = NewAddL},
            role_lib:cast(by_id, RoleId, {profile, apply_add, [NewAddL]}),
            save(?profile_reward_tab, NewReward);
        [] ->
            NInfoL = init_info(InfoL, []),
            Reward = #profile_reward{add_list = NInfoL, role_id = RoleId},
            role_lib:cast(by_id, RoleId, {profile, apply_add, [NInfoL]}),
            save(?profile_reward_tab, Reward);
        Err ->
            ?ERR("异步添加[Rid:~w]装饰[InfoL:~w]失败:~w", [RoleId, InfoL, Err]),
            skip
    end,
    ok;
cast_add(Unknow) ->
    ?ERR("异步添加装饰失败:~w", [Unknow]),
    ok.

%% @doc 异步删除
-spec async_del(#role{}, [term()]) -> ok.
async_del(#role{id = RoleId}, DelKeys) ->
    gen_server:cast(?MODULE, {del, RoleId, DelKeys}),
    ok.

cast_del(RoleId, DelKeys) ->
    case lookup(RoleId) of
        {ok, Reward = #profile_reward{add_list = AddList}} ->
            Fun = fun(Key, Acc) ->
                          lists:keydelete(Key, #profile_add.key, Acc)
                  end,
            NAddList = lists:foldl(Fun, AddList, DelKeys),
            case NAddList of
                [_ | _] ->
                    NReward = Reward#profile_reward{add_list = NAddList},
                    save(?profile_reward_tab, NReward),
                    ok;
                _ ->
                    ?INFO("[Rid~w]已无添加个性设置，删除数据", [RoleId]),
                    delete(?profile_reward_tab, RoleId),
                    ok
            end;
        Err ->
            ?ERR("删除[Rid:~w]个性设置[InfoL:~w]失败:~w", [RoleId, DelKeys, Err]),
            ok
    end.

%% @doc 查询个性化奖励
-spec lookup(RoleId :: tuple()) -> {ok, #profile_reward{}}.
lookup(RoleId) ->
    case ets:lookup(?profile_reward_tab, RoleId) of
        [Reward] -> {ok, Reward};
        _ -> false
    end.

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("[~w]正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_data() of
        ok ->
            ?INFO("[~w]启动完成", [?MODULE]),
            {ok, #state{}};
        Err ->
            ?ERR("[~w]启动失败[Err:~w]", [?MODULE, Err]),
            {stop, abnormal}
    end.

handle_call(_Request, _From, State) ->
    {reply, false, State}.

%% 异步添加聊天框、个性设置奖励
handle_cast({add, AddList}, State) ->
    case catch cast_add(AddList) of
        ok -> ok;
        Err ->
            ?ERR("发放装饰奖励[AddList:~w]失败:~w", [AddList, Err]),
            ok
    end,
    {noreply, State};

%% 异步删除聊天框、个性设置奖励
handle_cast({del, RoleId, DelIds}, State) ->
    case catch cast_del(RoleId, DelIds) of
        ok -> ok;
        Err ->
            ?ERR("[Rid:~w]删除[DelIds:~w]失败:~w", [RoleId, DelIds, Err]),
            ok
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    util:close_dets(?profile_reward_tab),
    ?INFO("[~w]完成关闭:~w", [?MODULE, Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 载入个性设置数据
load_data() ->
    {ok, ?profile_reward_tab} = dets:open_file(?profile_reward_tab, [{file, ?profile_reward_tab_path}, {keypos, #profile_reward.role_id}]),
    ?profile_reward_tab = ets:new(?profile_reward_tab, [set, named_table, public, {keypos, #profile_reward.role_id}]),
    ?profile_reward_tab = dets:to_ets(?profile_reward_tab, ?profile_reward_tab),
    check_data(),
    ok.

%% @doc 检查数据
check_data() ->
    Now = date:unixtime(),
    Fun = fun(Reward = #profile_reward{add_list = AddList}, Acc) ->
                  case overdue_data(AddList, Now, []) of
                      NAddList = [_ | _] ->
                          NReward = Reward#profile_reward{add_list = NAddList},
                          [NReward | Acc];
                      _ -> Acc
                  end
          end,
    AddL = ets:foldl(Fun, [], ?profile_reward_tab),
    save(?profile_reward_tab, AddL),
    ok.

%% @doc 过期数据
overdue_data(#profile_add{key = Bid, mod = avatar, ext = #{start_time := Time}}, Now) ->
    case avatar_data:get(Bid) of
        #avatar_frame_data{expire_type = ?item_expire_null} ->
            true;
        Data = #avatar_frame_data{} ->
            case avatar:init_frame(Data) of
                {ok, #avatar_frame{expire_time = ExpireTime}} ->
                    ExpireTime - (Now - Time) >= Now;
                _ -> false
            end;
        _ -> false
    end;
overdue_data(#profile_add{key = Bid, mod = say_frame, ext = #{start_time := Time}}, Now) ->
    case say_data:get(Bid) of
        #say_frame_data{expire_type = ?item_expire_null} ->
            true;
        Data = #say_frame_data{} ->
            case say_frame:init_frame(Data) of
                {ok, #say_frame{expire_time = ExpireTime}} ->
                    ExpireTime - (Now - Time) >= Now;
                _ -> false
            end;
        _ -> false
    end;
overdue_data(#profile_add{key = Bid, mod = honor, ext = #{start_time := Time}}, Now) ->
    case honor_data:get(Bid) of
        #honor_data{expire_type = ?item_expire_null} ->
            true;
        Data = #honor_data{} ->
            case honor:init_frame(Data) of
                {ok, #honor{expire_time = ExpireTime}} ->
                    ExpireTime - (Now - Time) >= Now;
                _ -> false
            end;
        _ -> false
    end;
overdue_data(_Add, _Now) -> true.

overdue_data([], _Now, Acc) -> Acc;
overdue_data([H | Rest], Now, Acc) ->
    NewAcc = case overdue_data(H, Now) of
                 true ->
                     [H | Acc];
                 _ -> Acc
             end,
    overdue_data(Rest, Now, NewAcc).

%% @doc 保存数据
save(Tab, Objs) ->
    try
        ets:insert(Tab, Objs),
        dets:insert(Tab, Objs),
        ok
    catch
        Type:Err ->
            ?ERR("保存[Tab:~w]数据错误[Type:~w][Err:~w][Objs:~w]", [Tab, Type, Err, Objs]),
            false
    end.

%% @doc 删除数据
delete(Tab, Key) ->
    try
        ets:delete(Tab, Key),
        dets:delete(Tab, Key),
        ok
    catch
        Type:Err ->
            ?ERR("删除[Tab:~w]数据错误[Type:~w][Err:~w][Key:~w]", [Tab, Type, Err, Key]),
            false
    end.

%% @doc 初始化奖励装饰
init_info([], Acc) -> Acc;
init_info([Info = #profile_add{key = Key} | T], Acc) ->
    case lists:keyfind(Key, #profile_add.key, Acc) of
        false ->
            init_info(T, [Info | Acc]);
        #profile_add{} ->                        % @todo 替换规则，策划未提供
            NewAcc = lists:keystore(Key, #profile_add.key, Acc, Info),
            init_info(T, NewAcc)
    end.
