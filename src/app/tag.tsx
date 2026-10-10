/* eslint-disable react-hooks/set-state-in-effect */
import React, { useEffect, useState, useCallback } from 'react';
import {
  StyleSheet,
  View,
  Text,
  FlatList,
  ActivityIndicator,
  TouchableOpacity,
  RefreshControl,
  Platform,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import * as Haptics from 'expo-haptics';
import { javhdz } from '@/services/javhdz';
import { Movie } from '@/services/types';
import { MovieCard } from '@/components/movie-card';
import { useAppTheme } from '@/context/theme-context';

export default function TagScreen() {
  const router = useRouter();
  const { colors } = useAppTheme();
  const params = useLocalSearchParams<{ tag: string; tagSlug: string }>();
  const [movies, setMovies] = useState<Movie[]>([]);
  const [actorName, setActorName] = useState<string>(params.tag || '');
  const [page, setPage] = useState<number>(1);
  const [totalPages, setTotalPages] = useState<number>(1);
  const [loading, setLoading] = useState<boolean>(true);
  const [loadingMore, setLoadingMore] = useState<boolean>(false);
  const [refreshing, setRefreshing] = useState<boolean>(false);

  const fetchTagMovies = useCallback(async (pageNum: number, isRefresh = false) => {
    if (!params.tagSlug) return;
    try {
      if (pageNum === 1 && !isRefresh) setLoading(true);
      const res = await javhdz.crawlTag(params.tagSlug, pageNum);
      if (res.actorName) setActorName(res.actorName);
      if (pageNum === 1) {
        setMovies(res.movies);
      } else {
        setMovies((prev) => {
          const existing = new Set(prev.map((m) => m.url));
          const added = res.movies.filter((m) => !existing.has(m.url));
          return [...prev, ...added];
        });
      }
      setPage(res.page);
      setTotalPages(res.totalPages);
    } catch (err) {
      console.error('Error fetching tag movies:', err);
    } finally {
      setLoading(false);
      setLoadingMore(false);
      setRefreshing(false);
    }
  }, [params.tagSlug]);

  useEffect(() => {
    fetchTagMovies(1);
  }, [fetchTagMovies]);

  const onRefresh = () => {
    setRefreshing(true);
    if (Platform.OS !== 'web') {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    }
    fetchTagMovies(1, true);
  };

  const onLoadMore = () => {
    if (loading || loadingMore || page >= totalPages) return;
    setLoadingMore(true);
    fetchTagMovies(page + 1);
  };

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: colors.background }]} edges={['top', 'left', 'right']}>
      {/* Header */}
      <View style={styles.header}>
        <TouchableOpacity
          style={[styles.iconCircle, { backgroundColor: colors.card, borderColor: colors.cardBorder }]}
          onPress={() => router.back()}
          activeOpacity={0.7}>
          <Ionicons name="arrow-back" size={20} color={colors.text} />
        </TouchableOpacity>

        <View style={[styles.titleBadge, { backgroundColor: colors.card, borderColor: colors.cardBorder }]}>
          <Text style={[styles.hashtag, { color: colors.primary }]}>#</Text>
          <Text style={[styles.headerTitle, { color: colors.text }]} numberOfLines={1}>
            {actorName}
          </Text>
        </View>

        <View style={{ width: 38 }} />
      </View>

      {loading ? (
        <View style={styles.centerBox}>
          <ActivityIndicator size="large" color={colors.primary} />
          <Text style={[styles.loadingText, { color: colors.textSecondary }]}>Đang tải tuyển tập...</Text>
        </View>
      ) : movies.length === 0 ? (
        <View style={styles.centerBox}>
          <Ionicons name="film-outline" size={54} color={colors.textMuted} />
          <Text style={[styles.emptyText, { color: colors.textSecondary }]}>Chưa có video nào trong danh mục này</Text>
        </View>
      ) : (
        <FlatList
          data={movies}
          keyExtractor={(item, index) => `${item.url}-${index}`}
          numColumns={2}
          columnWrapperStyle={styles.columnWrapper}
          contentContainerStyle={styles.listContent}
          renderItem={({ item }) => <MovieCard movie={item} numColumns={2} />}
          onEndReached={onLoadMore}
          onEndReachedThreshold={0.5}
          refreshControl={
            <RefreshControl refreshing={refreshing} onRefresh={onRefresh} tintColor={colors.primary} />
          }
          ListFooterComponent={
            loadingMore ? (
              <View style={styles.footerLoader}>
                <ActivityIndicator size="small" color={colors.primary} />
              </View>
            ) : null
          }
        />
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 16,
    paddingVertical: 10,
  },
  iconCircle: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: '#12141A',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.08)',
    justifyContent: 'center',
    alignItems: 'center',
  },
  titleBadge: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: '#12141A',
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 20,
    borderWidth: 1,
    borderColor: 'rgba(0, 229, 255, 0.3)',
    maxWidth: '70%',
  },
  hashtag: {
    color: '#00E5FF',
    fontWeight: '900',
    marginRight: 4,
    fontSize: 15,
  },
  headerTitle: {
    color: '#FFFFFF',
    fontSize: 14,
    fontWeight: '700',
  },
  centerBox: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    gap: 12,
  },
  loadingText: {
    color: '#8E92A2',
    fontSize: 14,
  },
  emptyText: {
    color: '#8E92A2',
    fontSize: 14,
  },
  listContent: {
    padding: 16,
    paddingBottom: 40,
  },
  columnWrapper: {
    justifyContent: 'space-between',
  },
  footerLoader: {
    paddingVertical: 16,
    alignItems: 'center',
  },
});
