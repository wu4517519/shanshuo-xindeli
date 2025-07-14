%%%-------------------------------------------------------------------
%%% @author liwl <loptimus2510@gmail.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 剧情RPC请求
%%% @end
%%% Created :  8 Mar 2017 by liwl <loptimus2510@gmail.com>
%%%-------------------------------------------------------------------
-module(drama_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("drama.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("log.hrl").

%% 剧情播放
handle(11100, {DramaId, Step}, Role = #role{m_drama = #m_drama{play_list = [DramaId | _]}}) ->
    ?DEBUG("[~ts]剧情播放[id:~w][step:~w]", [Role#role.name, DramaId, Step]),
    case drama:client_play(Role, DramaId, Step) of 
        NRole = #role{m_drama = #m_drama{play_list = [DramaId | _]}} ->
            {ok, NRole};
        NRole ->
            ?DEBUG("当前剧情结束:~w", [DramaId]),
            {reply, {}, NRole}
    end;
handle(11100, _, Role) ->
    {reply, {}, Role};

%% 跳过剧情
handle(11102, {DramaBid}, Role) ->
    case drama:skip(Role, DramaBid) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 播放引导心跳
handle(11121, {Id, N}, Role = #role{m_drama = MDrama = #m_drama{guide_list = List}}) ->
    NewList = case lists:keyfind(Id, 1, List) of 
        {Id, _, Time} -> lists:keyreplace(Id, 1, List, {Id, N, Time});
        _ -> List 
    end,
    NRole = Role#role{m_drama = MDrama#m_drama{guide_list = NewList}},
    ?DEBUG("~ts play_guide==Id:~w n:~w", [Role#role.name, Id, N]),
    {reply, {Id, N}, NRole};

%% 播放引导结束
handle(11122, {GuideId, IsSkip}, Role = #role{m_drama = MDrama = #m_drama{guide_list = List, finish_guide = FinishGuide}}) ->
    case lists:keymember(GuideId, 1, List) of 
        true ->
            ?DEBUG("~ts play_guide_finished==Id:~w IsSkip:~w", [Role#role.name, GuideId, IsSkip]),
            put(skip_guide, IsSkip),
            NRole1 = role_trigger:fire(#evt_finish_guide{base_id = GuideId}, Role#role{m_drama = MDrama#m_drama{guide_list = lists:keydelete(GuideId, 1, List), finish_guide = [{GuideId, IsSkip,rpc} | FinishGuide]}}),
            {ok, NRole} =
            case lists:member(GuideId, drama_data:get_const(home_pet_leap_id)) of
                true when IsSkip == ?true ->
                    home_pet_lib:fire_open(NRole1, #evt_finish_guide{base_id = drama_data:get_const(home_pet_dump_id)});
                _ ->
                    {ok, NRole1}
            end,
            erase(skip_guide),
            combat_drama:drama_finish(NRole, {guide_finish, GuideId}),
            log:save(task, {NRole, 1, GuideId, integer_to_binary(GuideId), 99, ?LS("引导"), util:fbin(?LS("客户端通知:~w"), [IsSkip])}),
            {reply, {}, NRole};
        _ ->
            {reply, {}, Role} 
    end;

handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]剧情协议错误[Cmd:~w][Data:~w]",[_Role#role.name, _Cmd, _Data]),
    {error, unknown_cmd_111}.
