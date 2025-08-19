%%----------------------------------------------------
%% 任务数据 此数据由工具生成
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(quest_data).
-export([
        list/0
        ,lev_list/1
        ,lev_classes_list/1
        ,type_list/1
        ,get/1
        ,type_name/1
        ,group/1
        ,phase_list/0
        ,get_phase/1
        ,dungeon_quest/1
    ]
).

-include("common.hrl").
-include("condition.hrl").
-include("quest.hrl").
-include("gain.hrl").

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc所有数据列表
-spec list() -> [integer()].
list() ->
    [{{list}}].

%% @doc 指定等级列表
-spec lev_list(integer()) -> [integer()].
{{lev_list}}
lev_list(_Lev) ->
    [].

%% @doc 指定等级指定职业列表
-spec lev_classes_list({integer(), integer()}) -> [integer()].
{{lev_classes_list}}
lev_classes_list({_Lev, _Classes}) ->
    [].

%% @doc 类型列表
{{type_list}}
type_list(_) -> [].

%% @doc 任务组
-spec group(integer()) -> [integer()].
{{group}}
group(_Lev) ->
    [].

%% @doc 基础数据
-spec get(integer()) -> {error, data_not_exists} | #quest_data{}.
{{get}}

get(_Id) -> {error, data_not_exists}.

%% 阶段列表
phase_list() -> [{{phase_list}}].

%% 阶段任务
{{get_phase}}
get_phase(_Phase) -> undefined.

%% 获取类型名
{{type_name}}
type_name(_) -> <<>>.

%% 剧情副本通关任务
{{dungeon_quest}}
dungeon_quest(_) -> [].
