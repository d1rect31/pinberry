import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketbase/pocketbase.dart';
import '../core/constants.dart';
import '../core/pocketbase_client.dart';
import '../models/comment_model.dart';

class CommentsState {
  final Map<String, List<CommentModel>> commentsByPin;
  final Set<String> loadingPins;
  final Set<String> submittingPins;
  final String? errorMessage;

  const CommentsState({
    this.commentsByPin = const {},
    this.loadingPins = const {},
    this.submittingPins = const {},
    this.errorMessage,
  });

  List<CommentModel> getComments(String pinId) => commentsByPin[pinId] ?? const [];

  bool isLoading(String pinId) => loadingPins.contains(pinId);

  bool isSubmitting(String pinId) => submittingPins.contains(pinId);

  CommentsState copyWith({
    Map<String, List<CommentModel>>? commentsByPin,
    Set<String>? loadingPins,
    Set<String>? submittingPins,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CommentsState(
      commentsByPin: commentsByPin ?? this.commentsByPin,
      loadingPins: loadingPins ?? this.loadingPins,
      submittingPins: submittingPins ?? this.submittingPins,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CommentsNotifier extends StateNotifier<CommentsState> {
  final PocketBase _pb;

  CommentsNotifier(this._pb) : super(const CommentsState());

  /// Fetches comments for a specific pin from PocketBase
  Future<void> fetchComments(String pinId) async {
    if (pinId.isEmpty) return;

    final newLoading = Set<String>.from(state.loadingPins)..add(pinId);
    state = state.copyWith(loadingPins: newLoading, clearError: true);

    try {
      final result = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.commentsCollection).getList(
          page: 1,
          perPage: 100,
          filter: 'pin = "$pinId"',
          sort: 'created',
          expand: 'user',
        ),
      );

      final comments = result.items.map((r) => CommentModel.fromRecord(r)).toList();
      final newMap = Map<String, List<CommentModel>>.from(state.commentsByPin);
      newMap[pinId] = comments;

      final updatedLoading = Set<String>.from(state.loadingPins)..remove(pinId);
      state = state.copyWith(
        commentsByPin: newMap,
        loadingPins: updatedLoading,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CommentsNotifier] Failed fetching comments for pin $pinId: $e');
      }
      final updatedLoading = Set<String>.from(state.loadingPins)..remove(pinId);
      state = state.copyWith(
        loadingPins: updatedLoading,
        errorMessage: 'Failed to load comments.',
      );
    }
  }

  /// Adds a new comment to a pin
  Future<bool> addComment(String pinId, String text) async {
    final userId = _pb.authStore.record?.id;
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(errorMessage: 'Please sign in to post comments.');
      return false;
    }

    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;

    final newSubmitting = Set<String>.from(state.submittingPins)..add(pinId);
    state = state.copyWith(submittingPins: newSubmitting, clearError: true);

    try {
      final record = await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.commentsCollection).create(
          body: {
            'user': userId,
            'pin': pinId,
            'text': trimmed,
          },
          expand: 'user',
        ),
      );

      final newComment = CommentModel.fromRecord(record);
      final currentList = state.getComments(pinId);
      final updatedList = List<CommentModel>.from(currentList)..add(newComment);

      final newMap = Map<String, List<CommentModel>>.from(state.commentsByPin);
      newMap[pinId] = updatedList;

      final updatedSubmitting = Set<String>.from(state.submittingPins)..remove(pinId);
      state = state.copyWith(
        commentsByPin: newMap,
        submittingPins: updatedSubmitting,
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CommentsNotifier] Failed posting comment for pin $pinId: $e');
      }
      final updatedSubmitting = Set<String>.from(state.submittingPins)..remove(pinId);
      state = state.copyWith(
        submittingPins: updatedSubmitting,
        errorMessage: 'Failed to post comment. Please try again.',
      );
      return false;
    }
  }

  /// Deletes a comment from a pin
  Future<bool> deleteComment(String pinId, String commentId) async {
    final currentList = state.getComments(pinId);
    final previousList = List<CommentModel>.from(currentList);

    // Optimistic removal
    final updatedList = currentList.where((c) => c.id != commentId).toList();
    final newMap = Map<String, List<CommentModel>>.from(state.commentsByPin);
    newMap[pinId] = updatedList;
    state = state.copyWith(commentsByPin: newMap, clearError: true);

    try {
      await PocketBaseService.instance.execute(
        (pb) => pb.collection(AppConstants.commentsCollection).delete(commentId),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CommentsNotifier] Failed deleting comment $commentId: $e');
      }
      // Rollback
      final rollbackMap = Map<String, List<CommentModel>>.from(state.commentsByPin);
      rollbackMap[pinId] = previousList;
      state = state.copyWith(
        commentsByPin: rollbackMap,
        errorMessage: 'Failed to delete comment. Please try again.',
      );
      return false;
    }
  }
}

final commentsProvider = StateNotifierProvider<CommentsNotifier, CommentsState>((ref) {
  final pb = ref.watch(pocketBaseClientProvider);
  return CommentsNotifier(pb);
});
